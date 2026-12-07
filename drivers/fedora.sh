#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Fedora driver — getfedora.org releases.json API + directory fallback.
# params: variant (default Workstation), arch (default x86_64)
# examples: Workstation, KDE, Xfce, Silverblue, Kinoite

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

arch=$(jq -r '.arch // "x86_64"' <<<"$params")
variant=$(jq -r '.variant // "Workstation"' <<<"$params")
[[ $arch =~ ^[a-zA-Z0-9_]+$ ]] || df_die "invalid arch parameter: $arch"
[[ $variant =~ ^[A-Za-z0-9_\ -]+$ ]] || df_die "invalid variant parameter: $variant"

variant_lc=$(printf '%s' "$variant" | tr '[:upper:]' '[:lower:]')

# Primary source: JSON API (includes SHA256).
api=$(df_fetch "https://fedoraproject.org/releases.json" 2>/dev/null || true)
if [[ -n $api ]] && jq -e 'type == "array"' >/dev/null 2>&1 <<<"$api"; then
  row=$(jq -er --arg a "$arch" --arg v "$variant_lc" '
    [ .[]
      | select(
          (.version | test("^[0-9]+$"))
          and .arch == $a
          and (((.variant | ascii_downcase) == $v) or ((.subvariant | ascii_downcase) == $v))
          and (.link | test("\\.iso$"))
          and ((.subvariant | ascii_downcase) != "ociarchive")
        )
    ]
    | if length == 0 then empty
      else sort_by(.version | tonumber) | last
           | [.version, (.link | split("/") | last), .link, (.sha256 // "")] | @tsv
      end
  ' <<<"$api" 2>/dev/null || true)

  if [[ -n $row ]]; then
    IFS=$'\t' read -r version filename url sha <<<"$row"
    if [[ $version =~ ^[0-9]+$ && $filename == *.iso && $url == https://* && ${sha,,} =~ ^[0-9a-f]{64}$ ]]; then
      df_emit_check "$version" "$filename" "$url" "${sha,,}"
      exit 0
    fi
  fi
fi

# Fallback: directory listing + CHECKSUM under releases/<n>/<Variant>/<arch>/iso/
base="https://download.fedoraproject.org/pub/fedora/linux/releases/"
index=$(df_fetch "$base" 2>/dev/null) || df_die "cannot fetch the Fedora release listing"
release=$(printf '%s\n' "$index" | grep -oE 'href="[0-9]+/"' | sed -E 's/.*"([0-9]+)\/".*/\1/' | sort -n | tail -n 1)
[[ -n $release ]] || df_die "no Fedora release found"

iso_dir="${base}${release}/${variant}/${arch}/iso/"
listing=$(df_fetch "$iso_dir" 2>/dev/null || true)
if [[ -z $listing ]]; then
  iso_dir="${base}${release}/Spins/${arch}/iso/"
  listing=$(df_fetch "$iso_dir" 2>/dev/null || true)
fi
[[ -n $listing ]] || df_die "cannot fetch Fedora ISO listing for $variant ($release)"
names=$(sed -nE 's/.*href="([^"]+)".*/\1/p' <<<"$listing" | sed -E 's#.*/##')
filename=$(printf '%s\n' "$names" | grep -E "^Fedora-.*-${arch}\\.iso$" | sort -V | tail -n 1)
[[ -n $filename ]] || df_die "no Fedora $variant ISO found for release $release"

# Find CHECKSUM file
sumfile=$(printf '%s\n' "$names" | grep -E '^Fedora-.*-CHECKSUM$' | sort -V | tail -n 1)
if [[ -z $sumfile ]]; then
  sumfile=$(printf '%s\n' "$names" | grep -E 'CHECKSUM' | head -n 1)
fi
[[ -n $sumfile ]] || df_die "cannot find Fedora CHECKSUM file in $iso_dir"

sums=$(df_fetch "${iso_dir}${sumfile}" 2>/dev/null) || df_die "cannot fetch Fedora CHECKSUM file"
sha=$(sed -nE 's/^SHA256 \(([^)]+)\) = ([0-9a-fA-F]{64})$/\1 \2/p' <<<"$sums" \
  | awk -v f="$filename" '$1 == f { print tolower($2); exit }')
[[ $sha =~ ^[0-9a-f]{64}$ ]] || df_die "missing or invalid SHA256 for $filename"

version="$release"
df_emit_check "$version" "$filename" "${iso_dir}${filename}" "$sha"
