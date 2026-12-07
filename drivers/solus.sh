#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Solus driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
edition=$(jq -r '.edition // "Budgie"' <<<"$params")
[[ $edition =~ ^[A-Za-z0-9_-]+$ ]] || df_die "invalid Solus edition: $edition"

index=$(df_fetch "https://downloads.getsol.us/isos/") || df_die "cannot fetch Solus ISO index"
mapfile -t dirs < <(printf '%s\n' "$index" | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' | sort -uV | tac)
((${#dirs[@]} > 0)) || df_die "cannot detect Solus release directories"

for rel in "${dirs[@]}"; do
  filename="Solus-${edition}-Release-${rel}.iso"
  url="https://downloads.getsol.us/isos/${rel}/${filename}"
  sums=$(df_fetch "${url}.sha256sum" 2>/dev/null || true)
  sha=$(awk '{print $1; exit}' <<<"$sums")
  if [[ $sha =~ ^[0-9a-fA-F]{64}$ ]]; then
    df_emit_check "$rel" "$filename" "$url" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
    exit 0
  fi
done

df_die "cannot find Solus $edition ISO with checksum"
