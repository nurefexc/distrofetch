<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 nurefexc -->

# Changelog

## 0.1.0 - 2026-12-07

- Initial `distrofetch` release.
- Generic filesystem-destination ISO sync (no device-specific logic).
- Modular driver architecture (`check` contract) with shared download/checksum/copy pipeline.
- Drivers: Arch, Debian, Manjaro, Fedora, Linux Mint, Puppy Linux, Ubuntu (+ official flavors), Zorin OS, openSUSE (Tumbleweed/Leap), Pop!_OS, Kali Linux, MX Linux, EndeavourOS, CachyOS.
- Commands: `run`, `status`/`list`, `verify`, `check`/`remote-status`, `check-config`, `prune`, `--progress`.
- Optional GPG signature verification (`off|warn|require`, global/per-target) with keyring helper in `contrib/keys/`.
- JSON run summary/report output, dry-run mode, destination overrides, lock/progress state.
- Smoke tests, Makefile, systemd/completion contrib files.
