# distrofetch — System Specification

Author: nurefexc. License: MIT.

## 1. Goal

A small, modular Linux CLI that keeps ISO images current in arbitrary filesystem locations. It avoids needless downloads and disk writes by comparing remote release versions with a persistent state file, runs as a single instance, and exposes live, queryable progress for external consumers (dunstify, xmobar, shell scripts).

The tool is storage-agnostic: destinations may be local directories, mounted network shares, backup disks, or staging paths. There is no device-specific logic. "What goes where" is decided by plain-text configuration or by CLI overrides, so the tool composes with ordinary Linux scripts.

## 2. Architecture and layout

```text
distrofetch/
├── distrofetch                    # Main CLI (orchestrator + progress query)
├── config.json                # Static configuration (sources, destinations, settings)
├── state.json                 # Persistent state (installed versions)
├── drivers/                   # Distro-specific version/checksum discovery
│   ├── arch.sh
│   ├── debian.sh
│   ├── manjaro.sh
│   ├── fedora.sh
│   ├── mint.sh
│   └── puppy.sh
├── lib/
│   └── common.sh              # Shared jq, atomic-write, HTTP, checksum helpers
├── watchers/
│   └── distrofetch-dunst.sh       # Optional dunstify progressbar watcher
├── tests/
│   └── smoke-test.sh          # Filesystem-based integration test
├── SPEC.md
├── README.md
└── LICENSE
```

### Runtime paths

- Config and state: project directory by default; overridable with `DISTROFETCH_CONFIG`, `DISTROFETCH_STATE`, `--config`, `--state`.
- Local download cache: `${XDG_CACHE_HOME:-~/.cache}/distrofetch/`. Downloads and checksum checks happen here before any destination is touched.
- Runtime lock and progress (tmpfs recommended): `${XDG_RUNTIME_DIR:-/run/user/$UID}/distrofetch/`
  - `lock` — `flock` file; only one synchronizer may run.
  - `progress.json` — live state of the current run.

## 3. Data structures

### 3.1. config.json

```json
{
  "destinations": {
    "default": "~/isos",
    "check_writable": true
  },
  "settings": {
    "keep_previous_version": false,
    "min_free_space_mb": 2048
  },
  "targets": [
    {
      "id": "arch-latest",
      "name": "Arch Linux",
      "driver": "arch",
      "params": {},
      "enabled": true,
      "destinations": ["~/isos/arch", "/backup/{filename}"]
    }
  ]
}
```

Destination entries may be directories (created if missing), paths containing `{filename}`, or explicit file paths ending in `.iso`. A target without `destinations` uses `destinations.default`. Multiple destinations are copied in order; state is written only after all copies succeed.

### 3.2. state.json

Written only after a successful download, checksum verification, and every configured copy.

```json
{
  "installed": {
    "arch-latest": {
      "version": "2026.11.01",
      "filename": "archlinux-2026.11.01-x86_64.iso",
      "sha256": "...",
      "updated_at": "2026-11-18T12:00:00Z"
    }
  }
}
```

### 3.3. progress.json (tmpfs)

Every update is atomic: write `progress.json.tmp`, then `mv` over `progress.json`. Polling clients never see a partially written file.

```json
{
  "running": true,
  "pid": 12345,
  "started_at": "2026-11-18T12:00:00Z",
  "overall": {
    "current_index": 2,
    "total_items": 8,
    "percent": 18
  },
  "current_item": {
    "id": "manjaro-kde",
    "name": "Manjaro KDE",
    "phase": "downloading",
    "percent": 45,
    "bytes_downloaded": 1845493760,
    "bytes_total": 4101097244
  },
  "last_error": null
}
```

Phases: `checking`, `downloading`, `verifying`, `copying`, `syncing`, `idle`, `error`.

## 4. Driver interface

Each driver is an executable script with one command:

```text
<driver> check <params_json>
```

It prints exactly one JSON object to stdout:

```json
{
  "version": "2026.11.01",
  "filename": "archlinux-2026.11.01-x86_64.iso",
  "url": "https://...",
  "sha256": "..."
}
```

Downloading is **not** implemented per driver. The orchestrator owns the single curl wrapper, progress parsing, checksum verification, and copying. A custom download method is only needed when a distro cannot be handled by a plain HTTPS URL, which none of the built-in drivers require.

Supported distributions: Arch Linux, Debian, Manjaro (editions), Fedora Workstation, Linux Mint (editions), Puppy Linux (BookwormPup64), Ubuntu, Kubuntu, Lubuntu, Xubuntu, Ubuntu MATE, Ubuntu Budgie, Ubuntu Studio, Edubuntu (separate drivers), Zorin OS, openSUSE (Tumbleweed, Leap), Pop!_OS, Kali Linux, MX Linux, EndeavourOS, CachyOS, SystemRescue, GParted Live, Clonezilla Live, Rescuezilla, antiX, Alpine Linux, Void Linux, NixOS, Ubuntu Server (ubuntu driver variant), Proxmox VE, AlmaLinux, Rocky Linux, Tails, Parrot OS, Linux Lite, Nobara, Vanilla OS, Tiny Core Linux, Solus, KDE neon, CentOS Stream.

## 5. Orchestrator behavior

### 5.1. CLI

```text
distrofetch [run|status|list|verify|check-config] [options]

--progress              human-readable live status
--progress --json       raw progress.json
--status / status       show configured targets and installed versions
--verify / verify       re-check local ISO checksums against state
--json                  JSON output (for status/verify/progress)
--dry-run               version checks only; no download, copy, or state write
--only ID               process only the selected target; repeatable
--verify-signature      verify GPG signatures when driver metadata is available
--gpg-keyring PATH      trusted keyring for signature verification
--dest PATH             override configured destinations; repeatable
--config PATH           alternative config.json
--state PATH            alternative state.json
--cache-dir PATH        alternative cache directory
--runtime-dir PATH      alternative lock/progress directory
-h, --help              usage
```

If another instance holds the lock, the program logs an error and exits with status 1. Exit code `2` means the run completed but one or more targets failed.

### 5.2. Workflow

1. Acquire `flock`; load and validate config/state; initialize progress.
2. For each enabled target:
   1. Set phase `checking`; call the driver.
   2. Compare the returned version and filename with the state entry. Skip only when they match **and** the ISO exists at every destination.
   3. Resolve destinations (global default, per-target list, or `--dest` override); create parent directories and check writability.
   4. Check free space in the cache and at every destination.
   5. Phase `downloading`: fetch into the cache with the shared curl wrapper; update progress atomically.
   6. Phase `verifying`: compare the checksum (SHA-256 or SHA-512). On mismatch, delete the cached file, record `last_error`, and continue with the next target. If signature verification is enabled, verify driver-provided GPG metadata (checksum-file signature before download, or detached file signature after checksum verification).
   7. Phase `copying`: copy to each destination with block-wise progress. If any copy fails, remove files copied during this attempt and leave previous versions untouched.
   8. Remove previous versions when `keep_previous_version` is false; clean the cache; update `state.json` atomically.
3. Phase `syncing`: flush filesystem buffers with `sync`.
4. Set `running: false`, `current_item: null`, preserve `last_error`, and release the lock.

A single mirror failure or bad checksum never aborts the whole run.

## 6. External integrations

### watchers/distrofetch-dunst.sh

Polls `distrofetch --progress --json` once per second by default. Uses a fixed notification ID and `string:x-dunst-stack-tag:distrofetch` plus `int:value:<percent>`, so the progressbar updates in place. When `running` becomes false it sends one summary notification and exits.

### xmobar

`distrofetch --progress --short` returns a single line such as:

```text
ISO 2/8 [Manjaro KDE: 45% downloading]
```

When idle it prints an empty string, so it occupies no bar space.

## 7. Implementation notes

- Bash 4+ with `jq` for **all** JSON handling. No regex-based JSON parsing.
- Dependencies: `jq`, `curl`, `sha256sum` (and `sha512sum` when a driver returns a SHA-512 checksum), `flock`, `df`, `dd`, `stat`, `sync`, `date`.
- Every JSON file write is atomic (`*.tmp` + `mv`).
- Progress percent for multiple destinations is split across the copy phase.
- New distro = one driver file plus one config entry.
- Source headers use `SPDX-License-Identifier: MIT` and `Copyright (c) 2026 nurefexc`.
