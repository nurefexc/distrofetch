#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Pop!_OS driver (System76 API).
# params:
#   release: 24.04|22.04 (default: 24.04)
#   channel: intel|nvidia (default: intel)
#   arch:    amd64 (default)

set -uo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

release=$(jq -r '.release // "24.04"' <<<"$params")
channel=$(jq -r '.channel // "intel"' <<<"$params")
arch=$(jq -r '.arch // "amd64"' <<<"$params")

[[ $release =~ ^[0-9]+\.[0-9]+$ ]] || df_die "invalid Pop!_OS release: $release"
[[ $channel =~ ^[a-z0-9_-]+$ ]] || df_die "invalid Pop!_OS channel: $channel"
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch parameter: $arch"

api="https://api.pop-os.org/builds/${release}/${channel}?arch=${arch}"
json=$(df_fetch "$api") || df_die "cannot fetch Pop!_OS build info: $api"

url=$(jq -r '.url // empty' <<<"$json")
sha=$(jq -r '.sha_sum // .sha256 // empty' <<<"$json")
version=$(jq -r '.version // empty' <<<"$json")
build=$(jq -r '.build // empty' <<<"$json")
[[ -n $url && -n $sha && -n $version ]] || df_die "incomplete Pop!_OS API response"

filename=$(basename -- "${url%%\?*}")
[[ $filename == *.iso ]] || df_die "unexpected Pop!_OS filename: $filename"

# Include build number to distinguish rebuilds of the same release.
full_version="$version"
[[ -n $build && $build != "null" ]] && full_version="${version}-${build}"

df_emit_check "$full_version" "$filename" "$url" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
