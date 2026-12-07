#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Nobara Linux driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
edition=$(jq -r '.edition // "Desktop"' <<<"$params")
[[ $edition =~ ^[A-Za-z0-9_-]+$ ]] || df_die "invalid Nobara edition: $edition"

page=$(df_fetch "https://nobaraproject.org/download-nobara/") || df_die "cannot fetch Nobara download page"
url=$(printf '%s\n' "$page" | grep -oE "https://nobara-images\\.nobaraproject\\.org/Nobara-[0-9.]+-${edition}-[0-9-]+\\.iso" | sort -V | tail -n 1)
[[ -n $url ]] || df_die "cannot find Nobara $edition ISO"

filename=$(basename -- "$url")
sha_url="${url}.sha256sum"
sums=$(df_fetch "$sha_url") || df_die "cannot fetch Nobara checksum: $sha_url"
sha=$(awk '{print $1; exit}' <<<"$sums")
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid Nobara SHA256"

version=$(printf '%s\n' "$filename" | sed -n 's/^Nobara-\([0-9.]\+\)-.*/\1/p')
[[ -n $version ]] || version="$filename"

df_emit_check "$version" "$filename" "$url" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
