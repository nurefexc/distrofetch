#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Fetch known ISO-signing keys into a dedicated gpg keyring for distrofetch.
# Usage: ./contrib/keys/fetch-keys.sh [output-keyring.gpg]
# Verify fingerprints in contrib/keys/README.md before trusting the result.

set -euo pipefail

out=${1:-./contrib/keys/trusted.gpg}
keyserver=${KEYSERVER:-hkps://keyserver.ubuntu.com}

command -v gpg >/dev/null 2>&1 || { echo "gpg is required" >&2; exit 1; }

mkdir -p -- "$(dirname -- "$out")"
tmpdir=$(mktemp -d)
trap 'rm -rf -- "$tmpdir"' EXIT
export GNUPGHOME="$tmpdir"
chmod 700 "$GNUPGHOME"

# Fingerprints (verify against official distro docs before use)
keys=(
  "843938DF228D22F7B3742BC0D94AA3F0EFE21092" # Ubuntu CD Image Automatic Signing Key (2012)
  "DF9B9C49EAA9298432589D76DA87E80D6294BE9B" # Debian CD signing key
  "27DEB15644C6B3CF3BD7D291300F846BA25BAE09" # Linux Mint ISO signing key
  "4AA4767BBC9C4B1D18AE28B77F2D434B9741E8AC" # Arch Linux ISO signing key (Pierre Schmitz)
)

for fp in "${keys[@]}"; do
  echo "Fetching $fp from $keyserver..." >&2
  gpg --batch --keyserver "$keyserver" --recv-keys "$fp"
done

gpg --batch --yes --output "$out" --export "${keys[@]}"
echo "Wrote keyring: $out" >&2
gpg --no-default-keyring --keyring "$out" --list-keys --with-colons | awk -F: '/^fpr:/{print "  fpr: " $10} /^uid:/{print "  uid: " $10}'
