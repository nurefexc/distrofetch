#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# EndeavourOS driver.
# params:
#   mirror: base mirror URL (default: https://mirror.alpix.eu/endeavouros/iso/)

set -uo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

mirror=$(jq -r '.mirror // ""' <<<"$params")
mirrors=()
if [[ -n $mirror ]]; then mirrors+=("${mirror%/}/"); fi
mirrors+=(
  "https://mirror.alpix.eu/endeavouros/iso/"
  "https://de.freedif.org/EndeavourOS/iso/"
  "https://mirrors.gigenet.com/endeavouros/iso/"
)
listing=""
used_mirror=""
for m in "${mirrors[@]}"; do
  listing=$(df_fetch "$m" 2>/dev/null) || continue
  used_mirror=$m
  break
done
[[ -n $used_mirror ]] || df_die "cannot fetch EndeavourOS ISO listing"
mirror=$used_mirror

# Filenames look like: EndeavourOS_Titan-Nova-2026.08.15.iso
filename=$(printf '%s\n' "$listing" \
  | grep -oE 'href="EndeavourOS_[^"]+\.iso"' \
  | sed 's/^href="//; s/"$//' \
  | grep -v '\.iso\.' \
  | sort -V | tail -n 1)
[[ -n $filename ]] || df_die "no EndeavourOS ISO found at $mirror"

# Version is the trailing date (YYYY.MM.DD) in the filename.
version=$(printf '%s\n' "$filename" | sed -n 's/.*-\([0-9]\{4\}\.[0-9]\{2\}\.[0-9]\{2\}\)\.iso$/\1/p')
[[ -n $version ]] || df_die "cannot parse EndeavourOS version from: $filename"

sha=""
checksum_file_url=""
# Prefer SHA512SUMS then sha512sum sidecar.
for sums_name in "${filename}.sha512sum" "${filename}.sha256sum" "sha512sum.txt" "sha256sum.txt"; do
  sums=$(df_fetch "${mirror}${sums_name}" 2>/dev/null || true)
  [[ -n $sums ]] || continue
  found=$(printf '%s\n' "$sums" | awk -v f="$filename" '{
    file=$2; gsub(/^\*/, "", file); sub(/^.*\//, "", file)
    if (file == f || $2 == f) { print $1; exit }
  }')
  if [[ -n $found ]]; then
    sha=$found
    checksum_file_url="${mirror}${sums_name}"
    break
  fi
done
[[ -n $sha ]] || df_die "cannot find checksum for EndeavourOS image: $filename"

extra=$(jq -n --arg sig "${mirror}${filename}.sig" --arg cf "$checksum_file_url" \
  '{sig_url:$sig, sig_type:"file-detached"} + (if $cf != "" then {checksum_file_url:$cf} else {} end)')
df_emit_check "$version" "$filename" "${mirror}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')" "$extra"
