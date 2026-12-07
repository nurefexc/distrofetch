<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 nurefexc -->

# Signature keyring

`distrofetch` can optionally verify GPG signatures when a driver provides signature metadata (`--verify-signature=warn|require`).

This directory documents a minimal trusted-key workflow. Verify fingerprints against official distro documentation before trusting them.

## Ubuntu / official Ubuntu flavors

- Ubuntu CD Image Automatic Signing Key (2012) `<cdimage@ubuntu.com>`
- Fingerprint: `8439 38DF 228D 22F7 B374 2BC0 D94A A3F0 EFE2 1092`
- Source: https://ubuntu.com/tutorials/how-to-verify-ubuntu

## Debian

- Debian CD signing key (current release key; verify on Debian's site before use)
- Common fingerprint: `DF9B 9C49 EAA9 2984 3258  9D76 DA87 E80D 6294 BE9B`
- Source: https://www.debian.org/CD/verify

## Linux Mint

- Linux Mint ISO signing key
- Fingerprint: `27DE B156 44C6 B3CF 3BD7  D291 300F 846B A25B AE09`
- Source: https://linuxmint-installation-guide.readthedocs.io/en/latest/verify.html

## Arch Linux

- Pierre Schmitz `<pierre@archlinux.org>` (Arch ISO signing key; verify current key on Arch website)
- Fingerprint: `4AA4 767B BC9C 4B1D 18AE  28B7 7F2D 434B 9741 E8AC`
- Source: https://archlinux.org/download/

## Usage

Create a dedicated keyring:

```bash
./contrib/keys/fetch-keys.sh /tmp/distrofetch-trusted.gpg
./distrofetch run --verify-signature=warn --gpg-keyring /tmp/distrofetch-trusted.gpg
```

Or use your normal GPG trust store (no `--gpg-keyring`).

Note: fingerprints can rotate. Always confirm against the distro's official verification page before trusting a key for `require` mode.
