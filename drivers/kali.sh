#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Kali Linux driver (current quarterly release).
# params:
#   image: installer|live|netinst (default: installer)
#   arch:  amd64 (default)

set -uo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

image=$(jq -r '.image // "installer"' <<<"$params")
arch=$(jq -r '.arch // "amd64"' <<<"$params")

case $image in
  installer|live|netinst) ;;
  *) df_die "unsupported Kali image type: $image (allowed: installer, live, netinst)" ;;
esac
[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch parameter: $arch"

base="https://cdimage.kali.org/current/"
sums=$(df_fetch "${base}SHA256SUMS") || df_die "cannot fetch Kali SHA256SUMS"

line=$(awk -v image="$image" -v arch="$arch" '
  {
    sha=$1; file=$2
    gsub(/^\*/, "", file)
    pat = "^kali-linux-[0-9]+(\\.[0-9]+)*-" image "-" arch "\\.iso$"
    if (file ~ pat) { print sha, file; exit }
  }
' <<<"$sums")
[[ -n $line ]] || df_die "no matching Kali ISO found (image=$image arch=$arch)"

read -r sha filename <<<"$line"
version=${filename#kali-linux-}
version=${version%-"${image}"-"${arch}".iso}
[[ $version =~ ^[0-9]+(\.[0-9]+)*$ ]] || df_die "cannot parse Kali version from: $filename"
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid SHA256 for $filename"

df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')" \
  "$(jq -n --arg cf "${base}SHA256SUMS" --arg cs "${base}SHA256SUMS.gpg" '{checksum_file_url:$cf, checksum_sig_url:$cs, sig_type:"checksum-file-detached"}')"
