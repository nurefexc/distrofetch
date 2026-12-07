#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# AlmaLinux driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
major=$(jq -r '.major // "10"' <<<"$params")
arch=$(jq -r '.arch // "x86_64"' <<<"$params")
edition=$(jq -r '.edition // "minimal"' <<<"$params")
[[ $major =~ ^[0-9]+$ ]] || df_die "invalid AlmaLinux major version: $major"
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch: $arch"
[[ $edition =~ ^[a-z0-9_-]+$ ]] || df_die "invalid edition: $edition"

base="https://repo.almalinux.org/almalinux/${major}/isos/${arch}/"
sums=$(df_fetch "${base}CHECKSUM") || df_die "cannot fetch AlmaLinux CHECKSUM"
# BSD format: SHA256 (filename) = hash
line=$(printf '%s\n' "$sums" | awk -v arch="$arch" -v ed="$edition" '
  match($0, /^SHA256 \(([^)]+)\) = ([0-9a-fA-F]+)$/, m) {
    f=m[1]; sha=m[2]
    if (f ~ ("^AlmaLinux-" "[0-9]+\\.[0-9]+-" arch "-" ed "\\.iso$")) { print sha, f }
  }
' | sort -V -k2 | tail -n 1)
[[ -n $line ]] || df_die "cannot find AlmaLinux ISO (major=$major arch=$arch edition=$edition)"
read -r sha filename <<<"$line"
version=$(printf '%s\n' "$filename" | sed -n 's/^AlmaLinux-\([0-9.]\+\)-.*/\1/p')
[[ -n $version ]] || df_die "cannot parse AlmaLinux version: $filename"

df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
