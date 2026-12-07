#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Rocky Linux driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
major=$(jq -r '.major // "10"' <<<"$params")
arch=$(jq -r '.arch // "x86_64"' <<<"$params")
edition=$(jq -r '.edition // "minimal"' <<<"$params")
[[ $major =~ ^[0-9]+$ ]] || df_die "invalid Rocky major version: $major"
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch: $arch"
[[ $edition =~ ^[a-z0-9_-]+$ ]] || df_die "invalid edition: $edition"

base="https://download.rockylinux.org/pub/rocky/${major}/isos/${arch}/"
sums=$(df_fetch "${base}CHECKSUM") || df_die "cannot fetch Rocky CHECKSUM"
line=$(printf '%s\n' "$sums" | awk -v arch="$arch" -v ed="$edition" '
  match($0, /^SHA256 \(([^)]+)\) = ([0-9a-fA-F]+)$/, m) {
    f=m[1]; sha=m[2]
    if (f ~ ("^Rocky-" "[0-9]+\\.[0-9]+(-[0-9.]+)?-" arch "-" ed "\\.iso$")) { print sha, f }
  }
' | sort -V -k2 | tail -n 1)
[[ -n $line ]] || df_die "cannot find Rocky ISO (major=$major arch=$arch edition=$edition)"
read -r sha filename <<<"$line"
version=$(printf '%s\n' "$filename" | sed -n 's/^Rocky-\([0-9.]\+\)-'"${arch}"'-.*/\1/p')
[[ -n $version ]] || df_die "cannot parse Rocky version: $filename"

df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
