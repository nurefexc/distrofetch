#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Tails driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
channel=$(jq -r '.channel // "stable"' <<<"$params")
arch=$(jq -r '.arch // "amd64"' <<<"$params")
asset_type=$(jq -r '.type // "iso"' <<<"$params")
[[ $channel =~ ^[a-z0-9_-]+$ ]] || df_die "invalid Tails channel: $channel"
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid Tails arch: $arch"
[[ $asset_type =~ ^[a-z0-9]+$ ]] || df_die "invalid Tails type: $asset_type"

json=$(df_fetch "https://tails.net/install/v2/Tails/${arch}/${channel}/latest.json") \
  || df_die "cannot fetch Tails metadata"
version=$(jq -r '.installations[0].version // empty' <<<"$json")
[[ -n $version ]] || df_die "cannot detect Tails version"

url=$(jq -r --arg t "$asset_type" '.installations[0]["installation-paths"][] | select(.type == $t) | .["target-files"][0].url // empty' <<<"$json" | head -n 1)
sha=$(jq -r --arg t "$asset_type" '.installations[0]["installation-paths"][] | select(.type == $t) | .["target-files"][0].sha256 // empty' <<<"$json" | head -n 1)
[[ -n $url && -n $sha ]] || df_die "cannot find Tails $asset_type asset"
filename=$(basename -- "$url")
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid Tails SHA256"

df_emit_check "$version" "$filename" "$url" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
