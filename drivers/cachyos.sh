#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# CachyOS driver.
# params:
#   edition: desktop|handheld (default: desktop)
#   arch:    x86_64 (default)

set -uo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

edition=$(jq -r '.edition // "desktop"' <<<"$params")
arch=$(jq -r '.arch // "x86_64"' <<<"$params")

case $edition in
  desktop|handheld) ;;
  *) df_die "unsupported CachyOS edition: $edition (allowed: desktop, handheld)" ;;
esac
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch parameter: $arch"

base="https://mirror.cachyos.org/ISO/${edition}/"
listing=$(df_fetch "$base") || df_die "cannot fetch CachyOS ISO listing"

# Dated build directories like 261123/
build=$(printf '%s\n' "$listing" \
  | grep -oE 'href="[0-9]+/"' | sed 's/^href="//; s/\/"$//' | sort -V | tail -n 1)
[[ -n $build ]] || df_die "no CachyOS build directory found"

dir="${base}${build}/"
sums=$(df_fetch "${dir}cachyos-${edition}-linux-${build}.iso.sha256" 2>/dev/null || true)
filename="cachyos-${edition}-linux-${build}.iso"

if [[ -z $sums ]]; then
  # Fallback: scan directory for the ISO and matching sha256 file.
  dir_listing=$(df_fetch "$dir") || df_die "cannot fetch CachyOS build listing: $dir"
  filename=$(printf '%s\n' "$dir_listing" \
    | grep -oE "href=\"cachyos-${edition}-linux-[^\"]+\\.iso\"" \
    | sed 's/^href="//; s/"$//' | sort -V | tail -n 1)
  [[ -n $filename ]] || df_die "no CachyOS ISO found in $dir"
  sums=$(df_fetch "${dir}${filename}.sha256") || df_die "cannot fetch CachyOS checksum: ${filename}.sha256"
fi

read -r sha _name _ <<<"$sums"
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid SHA256 for CachyOS $filename"

df_emit_check "$build" "$filename" "${dir}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')" \
  "$(jq -n --arg sig "${dir}${filename}.sig" --arg cf "${dir}${filename}.sha256" '{sig_url:$sig, sig_type:"file-detached", checksum_file_url:$cf}')"
