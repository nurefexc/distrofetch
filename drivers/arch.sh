#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Arch Linux driver — latest ISO from the official releng JSON API.
# Fallback: mirror directory listing + sha256sums.txt.
# The orchestrator performs the actual download; this script only emits check JSON.

set -uo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

API="https://archlinux.org/releng/releases/json/"
mirror=$(jq -r '.mirror // "https://geo.mirror.pkgbuild.com"' <<<"$params")
mirror=${mirror%/}
[[ $mirror == https://* ]] || df_die "mirror must be an https:// URL: $mirror"

api_json=$(df_fetch "$API" 2>/dev/null || true)
if [[ -n $api_json ]] && jq -e '.releases | type == "array"' >/dev/null 2>&1 <<<"$api_json"; then
  row=$(jq -c 'first(.releases[] | select(.available == true)) // empty' <<<"$api_json")
  if [[ -n $row ]] && jq -e '(.version // "") != "" and (.iso_url // "") != "" and ((.sha256_sum // "") | test("^[0-9a-fA-F]{64}$"))' >/dev/null 2>&1 <<<"$row"; then
    version=$(jq -r '.version' <<<"$row")
    path=$(jq -r '.iso_url' <<<"$row")
    sha=$(jq -r '.sha256_sum' <<<"$row" | tr '[:upper:]' '[:lower:]')
    filename=${path##*/}
    df_emit_check "$version" "$filename" "${mirror}${path}" "$sha" \
      "$(jq -n --arg sig "${mirror}${path}.sig" --arg cf "${mirror}${path%/*}/sha256sums.txt" '{sig_url:$sig, sig_type:"file-detached", checksum_file_url:$cf}')"
    exit 0
  fi
fi

# Fallback: undated archlinux-x86_64.iso is an alias; keep only the dated filename.
for base in \
  "https://mirror.pkgbuild.com/iso/latest/" \
  "https://mirrors.edge.kernel.org/archlinux/iso/latest/" \
  "https://mirror.rackspace.com/archlinux/iso/latest/"; do
  listing=$(df_fetch "$base" 2>/dev/null) || continue
  filename=$(printf '%s\n' "$listing" \
    | grep -oE 'href="archlinux-[0-9]{4}\.[0-9]{2}\.[0-9]{2}-x86_64\.iso"' \
    | sed 's/^href="//; s/"$//' | sort -u | tail -n 1)
  [[ -n $filename ]] || continue
  sums=$(df_fetch "${base}sha256sums.txt" 2>/dev/null) || continue
  sha=$(awk -v f="$filename" '$2 == f { print $1; exit }' <<<"$sums")
  [[ -n $sha ]] || continue
  version=${filename#archlinux-}
  version=${version%%-x86_64.iso}
  df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')" \
    "$(jq -n --arg sig "${base}${filename}.sig" --arg cf "${base}sha256sums.txt" '{sig_url:$sig, sig_type:"file-detached", checksum_file_url:$cf}')"
  exit 0
done

df_die "unable to discover the Arch Linux ISO"
