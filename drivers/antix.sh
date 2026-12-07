#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# antiX Linux driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
edition=$(jq -r '.edition // "full"' <<<"$params")
arch=$(jq -r '.arch // "x64"' <<<"$params")
[[ $edition =~ ^[a-z0-9_-]+$ ]] || df_die "invalid antiX edition: $edition"
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid antiX arch: $arch"

# Discover latest version directory from Final listing.
listing=$(df_fetch "https://sourceforge.net/projects/antix-linux/files/Final/") \
  || df_die "cannot fetch antiX Final listing"
version=$(printf '%s\n' "$listing" \
  | grep -oE 'antiX-[0-9]+(\.[0-9]+)*/' | sed 's#antiX-##; s#/$##' | sort -V | tail -n 1)
[[ -n $version ]] || df_die "cannot detect antiX version"

filename="antiX-${version}_${arch}-${edition}.iso"
base="https://sourceforge.net/projects/antix-linux/files/Final/antiX-${version}/"
readme=$(df_fetch "${base}README.txt/download" 2>/dev/null || df_fetch "${base}README.txt" 2>/dev/null || true)
[[ -n $readme ]] || df_die "cannot fetch antiX README.txt for $version"

sha=$(printf '%s\n' "$readme" | awk -v f="$filename" 'BEGIN{insha=0} /^sha256:/{insha=1; next} /^md5/{insha=0} insha && $2==f {print $1; exit}')
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "cannot find antiX SHA256 for $filename"

url="https://sourceforge.net/projects/antix-linux/files/Final/antiX-${version}/${filename}/download"
df_emit_check "$version" "$filename" "$url" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
