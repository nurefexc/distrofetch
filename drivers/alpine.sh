#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Alpine Linux driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
flavor=$(jq -r '.flavor // "standard"' <<<"$params")
arch=$(jq -r '.arch // "x86_64"' <<<"$params")
[[ $flavor =~ ^[a-z0-9_-]+$ ]] || df_die "invalid Alpine flavor: $flavor"
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid Alpine arch: $arch"

yaml=$(df_fetch "https://dl-cdn.alpinelinux.org/alpine/latest-stable/releases/${arch}/latest-releases.yaml") \
  || df_die "cannot fetch Alpine latest-releases.yaml"

# Parse the YAML block for the requested flavor.
line=$(awk -v flavor="alpine-${flavor}" '
  $1 == "-" {ver=""; sha=""; file=""; fl=""}
  $1 == "version:" {ver=$2}
  $1 == "flavor:" {fl=$2}
  $1 == "file:" {file=$2}
  $1 == "sha256:" {sha=$2}
  fl == flavor && ver != "" && file != "" && sha != "" && file ~ /\.iso$/ {print ver, file, sha; exit}
' <<<"$yaml")
[[ -n $line ]] || df_die "cannot find Alpine flavor '$flavor' for arch '$arch'"

read -r version filename sha <<<"$line"
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid Alpine SHA256"
[[ $filename == *.iso ]] || df_die "invalid Alpine ISO filename: $filename"

url="https://dl-cdn.alpinelinux.org/alpine/latest-stable/releases/${arch}/${filename}"
df_emit_check "$version" "$filename" "$url" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
