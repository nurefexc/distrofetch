#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Debian driver — current stable netinst ISO + SHA256SUMS from cdimage.debian.org.
# params: arch (default amd64), variant (default netinst)

set -uo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

arch=$(jq -r '.arch // "amd64"' <<<"$params")
variant=$(jq -r '.variant // "netinst"' <<<"$params")
[[ $arch =~ ^[a-z0-9_-]+$ ]] || df_die "invalid arch parameter: $arch"
[[ $variant =~ ^[a-z0-9_-]+$ ]] || df_die "invalid variant parameter: $variant"

case $variant in
  netinst|businesscard) iso_dir="iso-cd" ;;
  dvd-1|dvd-2|dvd-3) iso_dir="iso-dvd" ;;
  *) iso_dir="iso-cd" ;;
esac

for base in \
  "https://cdimage.debian.org/cdimage/release/current/${arch}/${iso_dir}/" \
  "https://cdimage.debian.org/debian-cd/current/${arch}/${iso_dir}/"; do

  sums=$(df_fetch "${base}SHA256SUMS" 2>/dev/null) || continue
  read -r sha filename < <(
    awk -v a="$arch" -v v="$variant" \
      '$2 ~ ("^debian-[0-9]+\\.[0-9]+\\.[0-9]+-" a "-" v "\\.iso$") { print $1, $2; exit }' \
      <<<"$sums"
  )
  [[ -n ${sha:-} && -n ${filename:-} ]] || continue

  version=${filename#debian-}
  version=${version%%-"${arch}"-"${variant}".iso}
  df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')" \
    "$(jq -n --arg cf "${base}SHA256SUMS" --arg cs "${base}SHA256SUMS.sign" '{checksum_file_url:$cf, checksum_sig_url:$cs, sig_type:"checksum-file-detached"}')"
  exit 0
done

df_die "unable to discover the Debian ISO"
