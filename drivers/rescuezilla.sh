#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Rescuezilla driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
variant=$(jq -r '.variant // "noble"' <<<"$params")
arch=$(jq -r '.arch // "64bit"' <<<"$params")
[[ $variant =~ ^[a-z0-9._-]+$ ]] || df_die "invalid Rescuezilla variant: $variant"
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch parameter: $arch"

json=$(df_fetch "https://api.github.com/repos/rescuezilla/rescuezilla/releases/latest") \
  || df_die "cannot fetch Rescuezilla release metadata"
version=$(jq -r '.tag_name // empty' <<<"$json")
[[ -n $version ]] || df_die "cannot detect Rescuezilla version"

filename="rescuezilla-${version}-${arch}.${variant}.iso"
url=$(jq -r --arg f "$filename" '.assets[] | select(.name == $f) | .browser_download_url' <<<"$json" | head -n 1)
[[ -n $url ]] || df_die "cannot find Rescuezilla asset: $filename"

sha_url=$(jq -r '.assets[] | select(.name == "SHA256SUM") | .browser_download_url' <<<"$json" | head -n 1)
[[ -n $sha_url ]] || df_die "cannot find Rescuezilla SHA256SUM asset"
sums=$(df_fetch "$sha_url") || df_die "cannot fetch Rescuezilla SHA256SUM"
sha=$(printf '%s\n' "$sums" | awk -v f="$filename" '$2 == f {print $1; exit}')
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "cannot find Rescuezilla SHA256 for $filename"

df_emit_check "$version" "$filename" "$url" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
