#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# KDE neon driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
edition=$(jq -r '.edition // "user"' <<<"$params")
image=$(jq -r '.image // "desk"' <<<"$params")
[[ $edition =~ ^[a-z0-9_-]+$ ]] || df_die "invalid KDE neon edition: $edition"
[[ $image =~ ^[a-z0-9_-]+$ ]] || df_die "invalid KDE neon image: $image"

base="https://files.kde.org/neon/images/${image}/${edition}/current/"
listing=$(df_fetch "$base") || df_die "cannot fetch KDE neon listing"
filename=$(printf '%s\n' "$listing" | grep -oE "neon-${edition}-${image}-[0-9-]+\\.iso" | sort -V | tail -n 1)
[[ -n $filename ]] || df_die "cannot find KDE neon ISO (image=$image edition=$edition)"

sha_file="${filename%.iso}.sha256sum"
sums=$(df_fetch "${base}${sha_file}" 2>/dev/null || true)
if [[ -z $sums ]]; then
  sums=$(df_fetch "${base}neon-${edition}-${image}-current.sha256sum" 2>/dev/null || true)
fi
sha=$(awk '{print $1; exit}' <<<"$sums")
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "cannot find KDE neon SHA256"

version=$(printf '%s\n' "$filename" | sed -n "s/^neon-${edition}-${image}-\\(.*\\)\\.iso$/\\1/p")
[[ -n $version ]] || version="$filename"

df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
