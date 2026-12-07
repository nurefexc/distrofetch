#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# GParted Live driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
arch=$(jq -r '.arch // "amd64"' <<<"$params")
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch parameter: $arch"

sums=$(df_fetch "https://gparted.org/gparted-live/stable/CHECKSUMS.TXT") \
  || df_die "cannot fetch GParted checksums"

# Grab SHA256 line for requested arch.
line=$(awk -v arch="$arch" 'BEGIN{found=0}
  /^### SHA256SUMS:/ {found=1; next}
  /^###/ {if(found) exit}
  found && $2 ~ ("^gparted-live-[0-9.]+-[0-9]+-" arch "\\.iso$") {print $1, $2; exit}
' <<<"$sums")
[[ -n $line ]] || df_die "cannot find GParted SHA256 for arch=$arch"
read -r sha filename <<<"$line"

version=${filename#gparted-live-}
version=${version%-"${arch}".iso}
[[ $version =~ ^[0-9]+(\.[0-9]+)*(-[0-9]+)?$ ]] || df_die "cannot parse GParted version: $filename"
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid SHA256 for GParted"

url="https://downloads.sourceforge.net/gparted/${filename}"
df_emit_check "$version" "$filename" "$url" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
