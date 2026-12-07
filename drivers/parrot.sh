#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Parrot OS driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
edition=$(jq -r '.edition // "security"' <<<"$params")
arch=$(jq -r '.arch // "amd64"' <<<"$params")
[[ $edition =~ ^[a-z0-9_-]+$ ]] || df_die "invalid Parrot edition: $edition"
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid Parrot arch: $arch"

listing=$(df_fetch "https://deb.parrot.sh/parrot/iso/") || df_die "cannot fetch Parrot ISO index"
version=$(printf '%s\n' "$listing" | grep -oE 'href="[0-9]+(\.[0-9]+)*/"' | sed 's/href="//; s/\/"//' | sort -V | tail -n 1)
[[ -n $version ]] || df_die "cannot detect Parrot version"

filename="Parrot-${edition}-${version}_${arch}.iso"
base="https://deb.parrot.sh/parrot/iso/${version}/"
sums=$(df_fetch "${base}signed-hashes.txt") || df_die "cannot fetch Parrot hashes"

sha=$(printf '%s\n' "$sums" | awk -v f="$filename" '$2 == f && $1 ~ /^[0-9a-fA-F]{64}$/ {print $1; exit}')
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "cannot find Parrot SHA256 for $filename"

df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
