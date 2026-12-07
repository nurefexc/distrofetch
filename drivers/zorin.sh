#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Zorin OS driver.
# params:
#   edition: core|lite|education (default: core)
#   series:  auto|18|17 (default: auto = latest available series)
#   arch:    64-bit (default)

set -uo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

edition=$(jq -r '.edition // "core"' <<<"$params")
series=$(jq -r '.series // "auto"' <<<"$params")
arch=$(jq -r '.arch // "64-bit"' <<<"$params")

case $edition in
  core|lite|education) ;;
  *) df_die "unsupported Zorin edition: $edition (allowed: core, lite, education)" ;;
esac
[[ $arch =~ ^[A-Za-z0-9._-]+$ ]] || df_die "invalid arch parameter: $arch"

# Mirror with stable directory listings and SHA256SUMS.txt files.
mirror="https://mirror.webworld.ie/zorinos"

if [[ $series == auto || $series == latest ]]; then
  listing=$(df_fetch "$mirror/") || df_die "cannot fetch Zorin mirror listing"
  series=$(printf '%s\n' "$listing" \
    | grep -oE 'href="[0-9]+/"' | sed 's/^href="//; s/\/"$//' | sort -V | tail -n 1)
fi
[[ $series =~ ^[0-9]+$ ]] || df_die "invalid Zorin series: $series"

sums=$(df_fetch "$mirror/$series/SHA256SUMS.txt") \
  || df_die "cannot fetch Zorin checksums: $mirror/$series/SHA256SUMS.txt"

# Pick the highest versioned ISO for the requested edition/arch.
# Example names: Zorin-OS-18.1-Core-64-bit.iso, Zorin-OS-17.3-Core-64-bit-r2.iso
edition_pat=$(printf '%s' "$edition" | awk '{print toupper(substr($0,1,1)) tolower(substr($0,2))}')
line=$(awk -v series="$series" -v edition="$edition_pat" -v arch="$arch" '
  {
    sha=$1; file=$2
    gsub(/^\*/, "", file)
    pat = "^Zorin-OS-" series "(\\.[0-9]+)?-" edition "-" arch "(-r[0-9]+)?\\.iso$"
    if (file ~ pat) {
      ver=file
      sub(/^Zorin-OS-/, "", ver)
      sub("-" edition "-" arch ".iso", "", ver)
      if (best_ver == "" || ver > best_ver) { best_ver=ver; best_sha=sha; best_file=file }
    }
  }
  END { if (best_file != "") print best_sha, best_file, best_ver }
' <<<"$sums")
[[ -n $line ]] || df_die "no matching Zorin ISO found (series=$series edition=$edition arch=$arch)"

read -r sha filename version <<<"$line"
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid SHA256 for $filename"
[[ $filename == *.iso ]] || df_die "invalid filename in checksum list: $filename"

df_emit_check "$version" "$filename" "$mirror/$series/$filename" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
