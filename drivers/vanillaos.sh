#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Vanilla OS driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
arch=$(jq -r '.arch // "amd64"' <<<"$params")
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch: $arch"

json=$(df_fetch "https://api.github.com/repos/Vanilla-OS/live-iso/releases/latest") \
  || df_die "cannot fetch Vanilla OS release metadata"
version=$(jq -r '.tag_name // empty' <<<"$json")
[[ -n $version ]] || df_die "cannot detect Vanilla OS version"

iso_name=$(jq -r --arg arch "$arch" '.assets[].name | select(test("Vanilla-OS-.*-" + $arch + ".*\\.iso$"))' <<<"$json" | sort -V | tail -n 1)
[[ -n $iso_name ]] || df_die "cannot find Vanilla OS ISO asset for arch=$arch"

url=$(jq -r --arg n "$iso_name" '.assets[] | select(.name == $n) | .browser_download_url' <<<"$json" | head -n 1)
sha_name="${iso_name%.iso}.sha256.txt"
sha_url=$(jq -r --arg n "$sha_name" '.assets[] | select(.name == $n) | .browser_download_url' <<<"$json" | head -n 1)
[[ -n $url && -n $sha_url ]] || df_die "cannot find Vanilla OS assets"

sums=$(df_fetch "$sha_url") || df_die "cannot fetch Vanilla OS checksum"
sha=$(awk '{print $1; exit}' <<<"$sums")
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid Vanilla OS SHA256"

df_emit_check "$version" "$iso_name" "$url" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
