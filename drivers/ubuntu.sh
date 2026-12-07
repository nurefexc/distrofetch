#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Ubuntu family driver — Ubuntu Desktop and official flavors.
# params:
#   flavor: ubuntu|kubuntu|lubuntu|xubuntu|ubuntumate|ubuntubudgie|ubuntustudio|edubuntu
#   release: lts|latest|<series> (default lts)
#   variant: desktop|live-server (default desktop)
#   arch: amd64 (default)

set -uo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

flavor=$(jq -r '.flavor // "ubuntu"' <<<"$params")
release_pref=$(jq -r '.release // "lts"' <<<"$params")
variant=$(jq -r '.variant // "desktop"' <<<"$params")
arch=$(jq -r '.arch // "amd64"' <<<"$params")

case $flavor in
  ubuntu)      prefix=ubuntu;      releases_root="https://releases.ubuntu.com";                         release_subdir="" ;;
  kubuntu)     prefix=kubuntu;     releases_root="https://cdimage.ubuntu.com/kubuntu/releases";          release_subdir="release" ;;
  lubuntu)     prefix=lubuntu;     releases_root="https://cdimage.ubuntu.com/lubuntu/releases";          release_subdir="release" ;;
  xubuntu)     prefix=xubuntu;     releases_root="https://cdimage.ubuntu.com/xubuntu/releases";          release_subdir="release" ;;
  ubuntumate)  prefix=ubuntu-mate; releases_root="https://cdimage.ubuntu.com/ubuntu-mate/releases";      release_subdir="release" ;;
  ubuntubudgie) prefix=ubuntu-budgie; releases_root="https://cdimage.ubuntu.com/ubuntu-budgie/releases"; release_subdir="release" ;;
  ubuntustudio) prefix=ubuntustudio; releases_root="https://cdimage.ubuntu.com/ubuntustudio/releases";   release_subdir="release" ;;
  edubuntu)    prefix=edubuntu;    releases_root="https://cdimage.ubuntu.com/edubuntu/releases";         release_subdir="release" ;;
  *) df_die "unsupported Ubuntu flavor: $flavor" ;;
esac

[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch parameter: $arch"
case $variant in
  desktop) suffix="-desktop-${arch}.iso" ;;
  live-server|server) suffix="-live-server-${arch}.iso" ;;
  *) df_die "unsupported variant: $variant (allowed: desktop, live-server)" ;;
esac

# Discover the release series. "lts" picks the newest even-year .04 series.
listing=$(df_fetch "${releases_root%/}") || df_die "cannot fetch the Ubuntu release listing"
series_list=$(printf '%s\n' "$listing" \
  | grep -oE 'href="[0-9]+\.[0-9]+/"' \
  | sed 's/^href="//; s/"$//; s#/$##' | sort -u)

if [[ $release_pref == lts ]]; then
  series=$(printf '%s\n' "$series_list" \
    | awk -F. '$2 == "04" && $1 % 2 == 0' | sort -V | tail -n 1)
elif [[ $release_pref == latest || $release_pref == current ]]; then
  series=$(printf '%s\n' "$series_list" | sort -V | tail -n 1)
else
  series=$release_pref
  [[ $series =~ ^[0-9]+\.[0-9]+$ ]] || df_die "invalid release parameter: $series"
fi
[[ -n $series ]] || df_die "no Ubuntu release series found for preference: $release_pref"

if [[ -n $release_subdir ]]; then
  base="${releases_root%/}/${series}/${release_subdir}/"
else
  base="${releases_root%/}/${series}/"
fi

sums=$(df_fetch "${base}SHA256SUMS") || df_die "cannot fetch Ubuntu SHA256SUMS: ${base}SHA256SUMS"
line=$(awk -v p="$prefix" -v s="$series" -v suf="$suffix" '
  BEGIN { gsub(/\./, "\\.", s) }
  {
    token = $2
    gsub(/^\*/, "", token)
    if (token ~ ("^" p "-" s "(\\.[0-9]+)?" suf "$")) { print $1, token; exit }
  }
' <<<"$sums")
[[ -n $line ]] || df_die "no matching ISO in SHA256SUMS for $flavor $series ($variant)"

read -r sha filename <<<"$line"
version=${filename#${prefix}-}
version=${version%"$suffix"}
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid SHA256 for $filename"
[[ $filename == *.iso ]] || df_die "invalid filename in SHA256SUMS: $filename"

df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr 'A-Z' 'a-z')" \
  "$(jq -n --arg cf "${base}SHA256SUMS" --arg cs "${base}SHA256SUMS.gpg" '{checksum_file_url:$cf, checksum_sig_url:$cs, sig_type:"checksum-file-detached"}')"
