#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Tiny Core Linux driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
arch=$(jq -r '.arch // "x86_64"' <<<"$params")
flavor=$(jq -r '.flavor // ""' <<<"$params")
series=$(jq -r '.series // "16.x"' <<<"$params")

[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid Tiny Core arch: $arch"
[[ $series =~ ^[0-9]+\.x$ ]] || df_die "invalid Tiny Core series: $series"

case $arch in
  x86_64|amd64) arch_dir="x86_64"; default_flavor="TinyCorePure64" ;;
  x86|i386)     arch_dir="x86";    default_flavor="CorePlus" ;;
  *) df_die "unsupported Tiny Core arch: $arch (use x86_64 or x86)" ;;
esac
[[ -n $flavor ]] || flavor=$default_flavor
[[ $flavor =~ ^[A-Za-z0-9]+$ ]] || df_die "invalid Tiny Core flavor: $flavor"

base="http://tinycorelinux.net/${series}/${arch_dir}/release/"
listing=$(df_fetch "$base") || df_die "cannot fetch Tiny Core release listing"
filename=$(printf '%s\n' "$listing" \
  | grep -oE "${flavor}-[0-9.]+\\.iso" | sort -V | tail -n 1)
[[ -n $filename ]] || df_die "cannot find Tiny Core ISO for flavor=$flavor arch=$arch"

version=${filename#"${flavor}-"}
version=${version%.iso}
[[ -n $version ]] || df_die "cannot parse Tiny Core version from: $filename"

md5_file=$(df_fetch "${base}${filename}.md5.txt") || df_die "cannot fetch Tiny Core md5"
md5=$(awk '{print $1; exit}' <<<"$md5_file")
[[ $md5 =~ ^[0-9a-fA-F]{32}$ ]] || df_die "invalid Tiny Core MD5 checksum"

df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$md5" | tr '[:upper:]' '[:lower:]')"
