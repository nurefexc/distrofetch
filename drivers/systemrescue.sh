#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# SystemRescue driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
arch=$(jq -r '.arch // "amd64"' <<<"$params")
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch parameter: $arch"

page=$(df_fetch "https://www.system-rescue.org/Download/") || df_die "cannot fetch SystemRescue download page"
filename=$(printf '%s\n' "$page" \
  | grep -oE "systemrescue-[0-9.]+-${arch}\\.iso" | sort -V | tail -n 1)
[[ -n $filename ]] || df_die "cannot detect SystemRescue ISO filename"

version=${filename#systemrescue-}
version=${version%-"${arch}".iso}
[[ $version =~ ^[0-9]+(\.[0-9]+)*$ ]] || df_die "cannot parse SystemRescue version"

base="https://fastly-cdn.system-rescue.org/releases/${version}/"
sha_file=$(df_fetch "${base}${filename}.sha256") || df_die "cannot fetch SystemRescue checksum"
sha=$(awk '{print $1; exit}' <<<"$sha_file")
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid SHA256 for SystemRescue"

df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
