#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# CentOS Stream driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
stream=$(jq -r '.stream // "10"' <<<"$params")
arch=$(jq -r '.arch // "x86_64"' <<<"$params")
edition=$(jq -r '.edition // "boot"' <<<"$params")
[[ $stream =~ ^[0-9]+$ ]] || df_die "invalid CentOS Stream version: $stream"
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch: $arch"
[[ $edition =~ ^[a-z0-9]+$ ]] || df_die "invalid edition: $edition"

base="https://mirror.stream.centos.org/${stream}-stream/BaseOS/${arch}/iso/"
sums=$(df_fetch "${base}SHA256SUM") || df_die "cannot fetch CentOS Stream SHA256SUM"

# Prefer dated ISO (not -latest- symlink) for stable version identity.
line=$(printf '%s\n' "$sums" | awk -v stream="$stream" -v arch="$arch" -v ed="$edition" '
  match($0, /^SHA256 \(([^)]+)\) = ([0-9a-fA-F]+)$/, m) {
    f=m[1]; sha=m[2]
    if (f ~ ("^CentOS-Stream-" stream "-[0-9.]+-" arch "-" ed "[.]iso$")) print sha, f
  }
' | sort -V -k2 | tail -n 1)
[[ -n $line ]] || df_die "cannot find CentOS Stream ISO (stream=$stream arch=$arch edition=$edition)"
read -r sha filename <<<"$line"

version=$(printf '%s\n' "$filename" | sed -n "s/^CentOS-Stream-${stream}-\\([0-9.]*\\)-${arch}-${edition}\\.iso$/\\1/p")
[[ -n $version ]] || version="${stream}-stream"

df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
