#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Void Linux driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
arch=$(jq -r '.arch // "x86_64"' <<<"$params")
libc=$(jq -r '.libc // "glibc"' <<<"$params")
edition=$(jq -r '.edition // "base"' <<<"$params")
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch: $arch"
[[ $edition =~ ^[a-z0-9_-]+$ ]] || df_die "invalid edition: $edition"

case $libc in
  glibc|gnu|"") libc_tag="" ;;
  musl) libc_tag="-musl" ;;
  *) df_die "invalid libc: $libc (allowed: glibc, musl)" ;;
esac

base="https://repo-default.voidlinux.org/live/current/"
sums=$(df_fetch "${base}sha256sum.txt") || df_die "cannot fetch Void checksums"

pattern="void-live-${arch}${libc_tag}-[0-9]+-${edition}[.]iso"
line=$(printf '%s\n' "$sums" | awk -v pat="$pattern" '
  # BSD: SHA256 (filename) = hash
  match($0, /^SHA256 \(([^)]+)\) = ([0-9a-fA-F]+)$/, m) {
    if (m[1] ~ ("^" pat "$")) { print m[2], m[1]; exit }
  }
  # GNU: hash  filename
  $2 ~ ("^" pat "$") { print $1, $2; exit }
')
[[ -n $line ]] || df_die "cannot find Void ISO for arch=$arch libc=$libc edition=$edition"
read -r sha filename <<<"$line"

version=$(printf '%s\n' "$filename" | sed -n "s/^void-live-${arch}${libc_tag}-\([0-9]\+\)-${edition}\.iso$/\1/p")
[[ -n $version ]] || df_die "cannot parse Void version from: $filename"
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid Void SHA256"

df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
