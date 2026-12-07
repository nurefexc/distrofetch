#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Manjaro driver — official products/download/x86 Nuxt payload.
# User-facing "kde" maps to the payload key "plasma"; the URL path stays "kde".

set -uo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

edition=$(jq -r '.edition // "kde"' <<<"$params")
case $edition in
  kde|plasma) key=plasma ;;
  gnome) key=gnome ;;
  xfce) key=xfce ;;
  *) df_die "unsupported Manjaro edition: $edition" ;;
esac

PAYLOAD_URL="https://manjaro.org/products/download/x86/_payload.json"
payload=$(df_fetch "$PAYLOAD_URL") || df_die "cannot fetch the Manjaro payload"

# The payload is a devalue-flattened array; the string containing "official" needs fromjson.
decoded=$(jq -c '([.[] | strings | select(test("official"))][0] // "{}") | fromjson' <<<"$payload") \
  || df_die "cannot decode the Manjaro payload"

url=$(jq -er --arg k "$key" '.official[$k].image // empty' <<<"$decoded") \
  || df_die "no ISO found for edition $edition"
sumurl=$(jq -er --arg k "$key" '.official[$k].checksum // empty' <<<"$decoded") \
  || df_die "no checksum URL found for edition $edition"
[[ $url == https://* && $sumurl == https://* ]] || df_die "non-absolute https URL in payload"

filename=${url##*/}
version=$(sed -E 's#^https://download\.manjaro\.org/[^/]+/([^/]+)/.*#\1#' <<<"$url")
[[ -n $version ]] || df_die "cannot extract the Manjaro version from: $url"

sums=$(df_fetch "$sumurl") || df_die "cannot fetch the Manjaro checksum: $sumurl"
sha=$(df_sha_from_text "$filename" <<<"$sums")
[[ $sha =~ ^[0-9a-f]{64}$ ]] || df_die "missing or invalid SHA256 for $filename"

df_emit_check "$version" "$filename" "$url" "$sha"
