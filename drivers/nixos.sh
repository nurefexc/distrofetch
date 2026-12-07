#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# NixOS driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
channel=$(jq -r '.channel // "latest"' <<<"$params")
variant=$(jq -r '.variant // "graphical"' <<<"$params")
arch=$(jq -r '.arch // "x86_64-linux"' <<<"$params")
[[ $variant =~ ^[a-z0-9_-]+$ ]] || df_die "invalid NixOS variant: $variant"
[[ $arch =~ ^[a-z0-9_-]+$ ]] || df_die "invalid NixOS arch: $arch"

if [[ $channel == "latest" || $channel == "stable" ]]; then
  page=$(df_fetch "https://nixos.org/download/") || df_die "cannot fetch NixOS download page"
  channel=$(printf '%s\n' "$page" \
    | grep -oE 'nixos-[0-9]+\.[0-9]+' | sed 's/^nixos-//' | sort -V | tail -n 1)
fi
[[ $channel =~ ^[0-9]+\.[0-9]+$ ]] || df_die "invalid NixOS channel: $channel"

base="https://channels.nixos.org/nixos-${channel}"
sha_file=$(df_fetch "${base}/latest-nixos-${variant}-${arch}.iso.sha256") \
  || df_die "cannot fetch NixOS checksum for channel=$channel variant=$variant"
read -r sha filename _ <<<"$sha_file"
[[ -n ${sha:-} && -n ${filename:-} ]] || df_die "cannot parse NixOS checksum"
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid NixOS SHA256"

filename=$(basename -- "$filename")
version=$(printf '%s\n' "$filename" | sed -n 's/^nixos-[^-]*-\(.*\)-'"${arch}"'\.iso$/\1/p')
[[ -n $version ]] || version="${channel}"

url="${base}/latest-nixos-${variant}-${arch}.iso"
df_emit_check "$version" "$filename" "$url" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
