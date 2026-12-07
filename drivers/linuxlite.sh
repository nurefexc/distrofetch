#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Linux Lite driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
arch=$(jq -r '.arch // "64bit"' <<<"$params")
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch: $arch"

page=$(df_fetch "https://www.linuxliteos.com/download.php") || df_die "cannot fetch Linux Lite download page"
filename=$(printf '%s\n' "$page" | grep -oE "linux-lite-[0-9.]+-${arch}\\.iso" | sort -V | tail -n 1)
[[ -n $filename ]] || df_die "cannot detect Linux Lite ISO filename"
version=$(printf '%s\n' "$filename" | sed -n 's/^linux-lite-\([0-9.]\+\)-.*/\1/p')
[[ -n $version ]] || df_die "cannot parse Linux Lite version"

# SHA256 shown on download page
sha=$(printf '%s\n' "$page" | grep -oE '[a-fA-F0-9]{64}' | head -n 1)
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "cannot find Linux Lite SHA256"

url="https://sourceforge.net/projects/linux-lite/files/${version}/${filename}/download"
df_emit_check "$version" "$filename" "$url" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
