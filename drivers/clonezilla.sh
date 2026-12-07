#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Clonezilla Live driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
arch=$(jq -r '.arch // "amd64"' <<<"$params")
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch parameter: $arch"

page=$(df_fetch "https://clonezilla.org/downloads/download.php?branch=stable") \
  || df_die "cannot fetch Clonezilla download page"
version=$(printf '%s\n' "$page" \
  | grep -oE 'clonezilla-live-[0-9.]+-[0-9]+-amd64\.iso' \
  | sed -E 's/^clonezilla-live-([0-9.]+-[0-9]+)-amd64\.iso$/\1/' \
  | sort -V | tail -n 1)
if [[ -z $version ]]; then
  version=$(printf '%s\n' "$page" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+-[0-9]+' | sort -V | tail -n 1)
fi
[[ -n $version ]] || df_die "cannot detect Clonezilla stable version"

filename="clonezilla-live-${version}-${arch}.iso"
sums=$(df_fetch "https://clonezilla.org/downloads/stable/data/CHECKSUMS.TXT") \
  || df_die "cannot fetch Clonezilla checksums"

sha=$(printf '%s\n' "$sums" | awk -v f="$filename" '$2 == f && $1 ~ /^[0-9a-fA-F]{64}$/ {print $1; exit}')
[[ -n $sha ]] || df_die "cannot find Clonezilla SHA256 for $filename"

url="https://downloads.sourceforge.net/clonezilla/${filename}"
df_emit_check "$version" "$filename" "$url" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
