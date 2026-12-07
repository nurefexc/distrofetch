#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# MX Linux driver.
# params:
#   edition: Xfce|KDE|Fluxbox (default: Xfce)
#   variant: ""|ahs (default: "")
#   channel: final|snapshot (default: final)
#   arch:    x64 (default)

set -uo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

edition=$(jq -r '.edition // "Xfce"' <<<"$params")
variant=$(jq -r '.variant // ""' <<<"$params")
channel=$(jq -r '.channel // "final"' <<<"$params")
arch=$(jq -r '.arch // "x64"' <<<"$params")

[[ $edition =~ ^[A-Za-z0-9_-]+$ ]] || df_die "invalid MX edition: $edition"
[[ $variant =~ ^[A-Za-z0-9_-]*$ ]] || df_die "invalid MX variant: $variant"
[[ $arch =~ ^[A-Za-z0-9_]+$ ]] || df_die "invalid arch: $arch"

# Prefer direct mirror directory listings (Final releases). Fall back to SourceForge.
if [[ $channel == final ]]; then
  for base in \
    "https://mirrors.rit.edu/mxlinux/mx-isos/MX/Final/${edition}/" \
    "https://mirror.math.princeton.edu/pub/mxlinux/isos/MX/Final/${edition}/"; do
    listing=$(df_fetch "$base" 2>/dev/null) || continue
    # Match MX-<ver>_<Edition>[_variant]_<arch>.iso
    pat="MX-[0-9.]+_${edition}"
    [[ -n $variant ]] && pat="${pat}_${variant}"
    pat="${pat}_${arch}\\.iso"
    filename=$(printf '%s\n' "$listing" \
      | grep -oE "href=\"${pat}\"" \
      | sed 's/^href="//; s/"$//' | sort -V | tail -n 1)
    [[ -n $filename ]] || continue
    sums=$(df_fetch "${base}${filename}.sha256" 2>/dev/null) || continue
    sha=$(awk '{print $1; exit}' <<<"$sums")
    [[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || continue
    version=$(printf '%s\n' "$filename" | sed -n 's/^MX-\([0-9][0-9.]*\).*/\1/p')
    [[ -n $version ]] || version="$filename"
    df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')" \
      "$(jq -n --arg cf "${base}${filename}.sha256" --arg sig "${base}${filename}.sig" '{checksum_file_url:$cf, sig_url:$sig, sig_type:"file-detached"}')"
    exit 0
  done
fi

# Fallback: SourceForge best_release.json (may point to a snapshot).
project=$(jq -r '.project // "mx-linux"' <<<"$params")
[[ $project =~ ^[A-Za-z0-9._-]+$ ]] || df_die "invalid SourceForge project: $project"
api="https://sourceforge.net/projects/${project}/best_release.json"
json=$(df_fetch "$api") || df_die "cannot fetch MX Linux release metadata: $api"
filename=$(jq -r '.release.filename // .platform_releases.linux.filename // empty' <<<"$json")
sha=$(jq -r '.release.sha256sum // .sha256sum // empty' <<<"$json")
[[ -n $filename && -n $sha ]] || df_die "incomplete MX Linux release metadata"
path=${filename#/}
filename=$(basename -- "$path")
if [[ -n $edition && $filename != *"$edition"* && $channel == final ]]; then
  df_die "MX Linux best release ($filename) does not match edition filter: $edition"
fi
version=$(printf '%s\n' "$filename" | sed -n 's/^MX-\([0-9][0-9.]*\).*/\1/p')
[[ -n $version ]] || version="$filename"
url="https://sourceforge.net/projects/${project}/files/${path}/download"
df_emit_check "$version" "$filename" "$url" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
