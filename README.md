# distrofetch

`distrofetch` keeps ISO images up to date in **any filesystem location**. It compares remote release versions with a local state file, downloads only what changed, verifies SHA256 checksums, and copies the result to one or more configured destinations.

It follows the Unix approach: one small tool, plain-text JSON config, composable CLI, readable status on stdout, and no hardware-specific assumptions. Scripts decide what goes where.

- [SPEC.md](SPEC.md) — full system specification
- [LICENSE](LICENSE) — MIT, copyright nurefexc

## Dependencies

```bash
# Arch
sudo pacman -S jq curl coreutils util-linux

# Debian / Ubuntu
sudo apt install jq curl coreutils util-linux
```

The optional dunst watcher also needs `dunstify`. xmobar needs nothing extra.

## Install

```bash
git clone <repo> ~/Projects/distrofetch
cd ~/Projects/distrofetch
chmod +x distrofetch drivers/*.sh watchers/*.sh tests/*.sh
```

Defaults:

| Purpose | Path |
|---|---|
| Config | `<project>/config.json` (override with `DISTROFETCH_CONFIG` or `--config`) |
| State | `<project>/state.json` (override with `DISTROFETCH_STATE` or `--state`) |
| Cache | `${XDG_CACHE_HOME:-~/.cache}/distrofetch` |
| Lock + progress | `${XDG_RUNTIME_DIR:-/run/user/$UID}/distrofetch` |
| Drivers | `<project>/drivers` (override with `DISTROFETCH_DRIVERS`) |

## Configuration

`config.json` defines the global fallback destination, per-target destinations, and the source drivers:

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

A destination entry may be:

- a **directory** — created if needed; the ISO filename is appended (e.g. `~/isos/arch`);
- a **path with `{filename}`** — the placeholder is replaced with the remote filename (e.g. `/backup/{filename}`);
- a **full file path** ending in `.iso` — used verbatim.

Multiple destinations per target are supported. The state is updated only after the download, checksum verification, and **all** copies succeed. `~` is expanded. If a target has no `destinations` array, `destinations.default` is used.

The `driver` field is either a name (`arch` → `drivers/arch.sh`) or a path. `enabled: false` skips an entry.

## Usage

```bash
./distrofetch                       # synchronize everything
./distrofetch run                   # same
./distrofetch status                # show configured targets and installed versions
./distrofetch status --json         # machine-readable status
./distrofetch verify                # re-check local ISO checksums against state
./distrofetch verify --only arch-latest
./distrofetch check                 # compare installed vs latest remote versions (no download)
./distrofetch check --json
./distrofetch check-config          # validate config/drivers without network
./distrofetch prune                 # list unreferenced .iso files (add --yes to remove)
./distrofetch --dry-run             # check versions only; no writes
./distrofetch --only zorin-core     # process only selected target(s)
./distrofetch --verify-signature=warn    # verify signatures when metadata exists; warn on issues
./distrofetch --verify-signature=require
./distrofetch run --json            # machine-readable run summary
./distrofetch --dest /srv/isos      # override all configured destinations for this run
./distrofetch --dest /srv/isos --dest /mnt/backup/isos
./distrofetch --progress            # human-readable live status
./distrofetch --progress --json     # raw progress.json for scripts
./distrofetch --progress --short    # one line for xmobar (empty when idle)
```

Other path options: `--config`, `--state`, `--cache-dir`, `--runtime-dir`, `--gpg-keyring`.

Signature verification is optional and off by default. Modes: `off`, `warn` (log and continue), `require` (fail target on missing/bad signature). Set globally with `--verify-signature=MODE` / `settings.signature_verification`, or per target with `signature_verification` in the target config. Use `--gpg-keyring PATH` or `settings.gpg_keyring` to pin a trusted keyring. `contrib/keys/` contains a documented key fetch helper.

A second instance exits immediately with status 1 (`flock`). Because there is no USB-specific logic, the same tool works for local mirrors, backup disks, NAS mounts, or a staging directory.

Exit codes: `0` success, `1` runtime/config/lock error, `2` partial failure (one or more targets failed while others continued).

## Built-in drivers

| Driver | Version / URL source | Checksum source |
|---|---|---|
| `arch` | `archlinux.org/releng/releases/json/` (mirror listing fallback) | `sha256_sum` / `sha256sums.txt` |
| `debian` | `cdimage.debian.org/.../current/<arch>/iso-cd/` | `SHA256SUMS` |
| `manjaro` | `manjaro.org/products/download/x86/_payload.json` | `<iso>.sha256` on the CDN |
| `fedora` | `getfedora.org/releases.json` (listing fallback) | `sha256` / `*-CHECKSUM` |
| `mint` | `mirrors.edge.kernel.org/linuxmint/stable/` | `sha256sum.txt` |
| `puppy` | `distro.ibiblio.org/puppylinux/puppy-bookwormpup/BookwormPup64/` | `<iso>.iso-checksum.txt` |
| `ubuntu` | `releases.ubuntu.com` (Ubuntu Desktop) | `SHA256SUMS` |
| `kubuntu` | `cdimage.ubuntu.com/kubuntu` | `SHA256SUMS` |
| `lubuntu` | `cdimage.ubuntu.com/lubuntu` | `SHA256SUMS` |
| `xubuntu` | `cdimage.ubuntu.com/xubuntu` | `SHA256SUMS` |
| `ubuntu-mate` | `cdimage.ubuntu.com/ubuntu-mate` | `SHA256SUMS` |
| `ubuntu-budgie` | `cdimage.ubuntu.com/ubuntu-budgie` | `SHA256SUMS` |
| `ubuntustudio` | `cdimage.ubuntu.com/ubuntustudio` | `SHA256SUMS` |
| `edubuntu` | `cdimage.ubuntu.com/edubuntu` | `SHA256SUMS` |
| `zorin` | `mirror.webworld.ie/zorinos/` directory listings | `SHA256SUMS.txt` |
| `opensuse` | `download.opensuse.org` (Tumbleweed/Leap) | `.sha256` / `.sha512` sidecar |
| `popos` | `api.pop-os.org` build API | API `sha_sum` |
| `kali` | `cdimage.kali.org/current/` | `SHA256SUMS` |
| `mxlinux` | SourceForge `best_release.json` | release `sha256sum` |
| `endeavouros` | EndeavourOS mirror directory listing | `.sha512sum` sidecar |
| `cachyos` | `mirror.cachyos.org` dated ISO directories | `.iso.sha256` sidecar |
| `systemrescue` | `system-rescue.org` download page + CDN releases | `.iso.sha256` |
| `gparted` | `gparted.org` stable CHECKSUMS | `CHECKSUMS.TXT` (SHA256) |
| `clonezilla` | `clonezilla.org` stable release | `CHECKSUMS.TXT` (SHA256) |
| `rescuezilla` | GitHub releases API | `SHA256SUM` asset |
| `antix` | SourceForge Final listing + README | `README.txt` (SHA256) |
| `alpine` | `dl-cdn.alpinelinux.org` latest-releases.yaml | YAML `sha256` |
| `void` | `repo-default.voidlinux.org/live/current` | `sha256sum.txt` |
| `nixos` | `channels.nixos.org` release channels | `.iso.sha256` |
| `proxmox` | `enterprise.proxmox.com/iso` | `SHA256SUMS` |
| `almalinux` | `repo.almalinux.org` | `CHECKSUM` (SHA256) |
| `rocky` | `download.rockylinux.org` | `CHECKSUM` (SHA256) |
| `tails` | `tails.net` install JSON API | JSON `sha256` |
| `parrot` | `deb.parrot.sh/parrot/iso` | `signed-hashes.txt` (SHA256) |
| `linuxlite` | `linuxliteos.com` + SourceForge | download page SHA256 |
| `nobara` | `nobaraproject.org` download page | `.iso.sha256sum` |
| `vanillaos` | GitHub releases API | `.sha256.txt` asset |
| `tinycore` | `tinycorelinux.net` release listing | `.iso.md5.txt` (MD5) |
| `solus` | `downloads.getsol.us` ISO releases | `.iso.sha256sum` |
| `kdeneon` | `files.kde.org/neon/images` | `.sha256sum` |
| `centos` | `mirror.stream.centos.org` | `SHA256SUM` |

Every driver implements only `check`; download, verification, and copying are shared by the orchestrator. The checksum field may be SHA-256 or SHA-512 hex.

## Adding a distro

1. Create `drivers/<name>.sh`. For `check <params_json>` it must print one JSON object to stdout:

   ```json
   {
     "version": "1.2.3",
     "filename": "distro-1.2.3-x86_64.iso",
     "url": "https://...",
     "sha256": "64 hex characters"
   }
   ```

   `lib/common.sh` provides `df_fetch`, `df_emit_check`, `df_sha_from_text`, and `df_latest_version`.

2. Add a target entry to `config.json`, including its destination(s).

## xmobar

```haskell
Run Com "/home/nurefexc/Projects/distrofetch/distrofetch" ["--progress", "--short"] "isk" 10
```

Use `%isk%` in the template. When idle, the output is an empty string, so it takes no space.

## dunstify watcher

```bash
./watchers/distrofetch-dunst.sh &
# or with an explicit CLI path:
./watchers/distrofetch-dunst.sh /home/nurefexc/Projects/distrofetch/distrofetch
```

The progressbar is updated in place using a fixed notification ID and `x-dunst-stack-tag`. A final summary is shown when the run stops, then the watcher exits.

## Tests

```bash
./tests/smoke-test.sh
```

The test uses a local HTTP server and mock drivers. It covers full runs, error tolerance, checksum mismatch handling, multi-destination copying, `--dest` overrides, state updates, cache cleanup, all progress query modes, dry-run, and flock.

Set `KEEP_TEST_DIR=1` to keep the temporary directory for inspection.

## Packaging and automation

```bash
make test
make check
sudo make install PREFIX=/usr/local
```

The `contrib/` directory contains optional integration examples:

- `contrib/systemd/distrofetch.service` and `contrib/systemd/distrofetch.timer` (user service/timer)
- `contrib/completions/distrofetch.bash` and `contrib/completions/_distrofetch` (shell completion)
- `contrib/keys/fetch-keys.sh` and `contrib/keys/README.md` (trusted GPG keyring helper)

---

Author: **nurefexc**. Licensed under the MIT License.
