#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Puppy Linux driver — BookwormPup64 from the official ibiblio directory.
# The checksum file is <iso>-checksum.txt; older releases contain MD5 and SHA256 sections.

set -uo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

variant=$(jq -r '.variant // "BookwormPup64"' <<<"$params")
[[ $variant =~ ^[A-Za-z0-9_-]+$ ]] || df_die "invalid variant parameter: $variant"
[[ $variant == BookwormPup64 ]] || df_die "this driver supports only BookwormPup64: $variant"

base=$(jq -r '.base_url // "https://distro.ibiblio.org/puppylinux/puppy-bookwormpup/BookwormPup64"' <<<"$params")
base=${base%/}
[[ $base == https://* ]] || df_die "base_url must be an https:// URL: $base"

listing=$(df_fetch "$base/") || df_die "cannot fetch the Puppy version listing"
version=$(printf '%s\n' "$listing" \
  | grep -oE 'href="[0-9]+\.[0-9]+\.[0-9]+/"' \
  | sed -E 's#href="([0-9]+\.[0-9]+\.[0-9]+)/"#\1#' | df_latest_version)
[[ -n $version ]] || df_die "no Puppy version directory found"

filename="${variant}_${version}.iso"
url="${base}/${version}/${filename}"
sums=$(df_fetch "${url}-checksum.txt") || df_die "cannot fetch the Puppy checksum file"

sha=$(df_sha_from_text "$filename" <<<"$sums")
[[ $sha =~ ^[0-9a-f]{64}$ ]] || df_die "missing or invalid SHA256 for $filename"

df_emit_check "$version" "$filename" "$url" "$sha"
