#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Linux Mint driver — latest stable release, edition: cinnamon|mate|xfce.
# Source: kernel.org mirror (the official release host may be unreachable).

set -uo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

edition=$(jq -r '.edition // "cinnamon"' <<<"$params")
case $edition in
  cinnamon|mate|xfce) ;;
  *) df_die "invalid edition: $edition (allowed: cinnamon, mate, xfce)" ;;
esac

for base in \
  "https://mirrors.edge.kernel.org/linuxmint/stable/" \
  "https://ftp.acc.umu.se/mirror/linuxmint.com/iso/stable/"; do

  listing=$(df_fetch "$base" 2>/dev/null) || continue
  version=$(printf '%s\n' "$listing" \
    | grep -oE 'href="[0-9]+(\.[0-9]+)*/"' \
    | sed 's/^href="//; s/"$//; s#/$##' | df_latest_version)
  [[ -n $version ]] || continue

  sums=$(df_fetch "${base}${version}/sha256sum.txt" 2>/dev/null) || continue
  read -r sha filename < <(
    awk -v e="$edition" \
      '$2 ~ ("^\\*linuxmint-[0-9]+(\\.[0-9]+)?-" e "-64bit\\.iso$") { sub(/^\*/, "", $2); print $1, $2; exit }' \
      <<<"$sums"
  )
  [[ -n ${sha:-} && -n ${filename:-} ]] || continue

  df_emit_check "$version" "$filename" "${base}${version}/${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')" \
    "$(jq -n --arg cf "${base}${version}/sha256sum.txt" --arg cs "${base}${version}/sha256sum.txt.gpg" '{checksum_file_url:$cf, checksum_sig_url:$cs, sig_type:"checksum-file-detached"}')"
  exit 0
done

df_die "unable to discover the Linux Mint ISO"
