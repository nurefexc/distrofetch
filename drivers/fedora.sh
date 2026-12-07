#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Fedora driver — getfedora.org releases.json API.
# Fallback: download.fedoraproject.org directory listing + PGP CHECKSUM file.
# params: variant (default Workstation), arch (default x86_64)

set -uo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

arch=$(jq -r '.arch // "x86_64"' <<<"$params")
variant=$(jq -r '.variant // "Workstation"' <<<"$params" | tr '[:upper:]' '[:lower:]')
[[ $arch =~ ^[a-zA-Z0-9_]+$ ]] || df_die "invalid arch parameter: $arch"
[[ $variant == workstation ]] || df_die "this driver supports only Workstation: $variant"

# Primary source: JSON API (includes the SHA256).
api=$(df_fetch "https://getfedora.org/releases.json" 2>/dev/null || true)
if [[ -n $api ]] && jq -e 'type == "array"' >/dev/null 2>&1 <<<"$api"; then
  row=$(jq -er --arg a "$arch" '
    [ .[]
      | select(
          (.version | test("^[0-9]+$"))
          and .arch == $a
          and ((.variant | ascii_downcase) == "workstation")
          and (.link | test("/releases/[0-9]+/Workstation/[^/]+/iso/Fedora-Workstation-Live-.*\\.iso$"))
        )
    ]
    | if length == 0 then empty
      else max_by(.version | tonumber)
           | [.version, (.link | split("/") | last), .link, .sha256] | @tsv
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

# Fallback: directory listing + CHECKSUM.
base="https://download.fedoraproject.org/pub/fedora/linux/releases/"
index=$(df_fetch "$base" 2>/dev/null) || df_die "cannot fetch the Fedora release listing"
release=$(printf '%s\n' "$index" | grep -oE 'href="[0-9]+/"' | sed -E 's/.*"([0-9]+)\/".*/\1/' | sort -n | tail -n 1)
[[ -n $release ]] || df_die "no Fedora release found"

iso_dir="${base}${release}/Workstation/${arch}/iso/"
listing=$(df_fetch "$iso_dir" 2>/dev/null) || df_die "cannot fetch the Fedora ISO listing: $iso_dir"

# Apache uses relative hrefs, h5ai uses absolute ones; keep only the basename.
names=$(sed -nE 's/.*href="([^"]+)".*/\1/p' <<<"$listing" | sed -E 's#.*/##')
filename=$(printf '%s\n' "$names" | grep -E '^Fedora-Workstation-Live-[0-9].*\.x86_64\.iso$' | sort -V | tail -n 1)
[[ -n $filename ]] || df_die "no Fedora Workstation Live ISO found for release $release"

# The CHECKSUM name omits "Live": Fedora-Workstation-<build>-x86_64-CHECKSUM
sumfile=$(printf '%s\n' "$names" | grep -E '^Fedora-Workstation-[0-9].*-x86_64-CHECKSUM$' | sort -V | tail -n 1)
if [[ -z $sumfile ]]; then
  build=$(sed -E 's/^Fedora-Workstation-Live-(.*)\.x86_64\.iso$/\1/' <<<"$filename")
  sumfile="Fedora-Workstation-${build}-x86_64-CHECKSUM"
fi

sums=$(df_fetch "${iso_dir}${sumfile}" 2>/dev/null) || df_die "cannot fetch the Fedora CHECKSUM file"
sha=$(sed -nE 's/^SHA256 \(([^)]+)\) = ([0-9a-fA-F]{64})$/\1 \2/p' <<<"$sums" \
  | awk -v f="$filename" '$1 == f { print tolower($2); exit }')
[[ $sha =~ ^[0-9a-f]{64}$ ]] || df_die "missing or invalid SHA256 for $filename"

version=$(sed -E 's/^Fedora-Workstation-Live-([0-9]+)-.*/\1/' <<<"$filename")
df_emit_check "$version" "$filename" "${iso_dir}${filename}" "$sha"
