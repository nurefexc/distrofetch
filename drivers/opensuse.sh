#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# openSUSE driver (Tumbleweed and Leap).
# params:
#   variant: tumbleweed|leap (default: tumbleweed)
#   image:   dvd|net|offline (default: dvd for tumbleweed, offline for leap)
#   arch:    x86_64 (default)

set -uo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}

variant=$(jq -r '.variant // "tumbleweed"' <<<"$params")
arch=$(jq -r '.arch // "x86_64"' <<<"$params")
image=$(jq -r '.image // ""' <<<"$params")

[[ $arch =~ ^[a-z0-9_]+$ ]] || df_die "invalid arch parameter: $arch"

case $variant in
  tumbleweed)
    [[ -n $image ]] || image=dvd
    case $image in
      dvd) prefix="openSUSE-Tumbleweed-DVD-${arch}-Current" ;;
      net) prefix="openSUSE-Tumbleweed-NET-${arch}-Current" ;;
      *) df_die "unsupported Tumbleweed image: $image (allowed: dvd, net)" ;;
    esac
    base="https://download.opensuse.org/tumbleweed/iso/"
    sums=$(df_fetch "${base}${prefix}.iso.sha256") \
      || df_die "cannot fetch openSUSE Tumbleweed checksum"
    # Format: "<sha256>  <filename>"
    read -r sha filename _ <<<"$sums"
    [[ -n ${sha:-} && -n ${filename:-} ]] || df_die "cannot parse openSUSE Tumbleweed checksum"
    [[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid SHA256 for openSUSE Tumbleweed"
    filename=$(basename -- "$filename")
    # Snapshot filename carries the version, e.g. ...-Snapshot20261204-Media.iso
    version=$(printf '%s\n' "$filename" | sed -n 's/.*Snapshot\([0-9]\+\).*/\1/p')
    [[ -n $version ]] || version="current"
    df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
    ;;
  leap)
    [[ -n $image ]] || image=offline
    release=$(jq -r '.release // "16.0"' <<<"$params")
    [[ $release =~ ^[0-9]+(\.[0-9]+)?$ ]] || df_die "invalid Leap release: $release"
    case $image in
      offline)
        filename="Leap-${release}-offline-installer-${arch}.install.iso"
        base="https://download.opensuse.org/distribution/leap/${release}/offline/"
        ;;
      net)
        filename="Leap-${release}-online-installer-${arch}.install.iso"
        base="https://download.opensuse.org/distribution/leap/${release}/offline/"
        ;;
      *) df_die "unsupported Leap image: $image (allowed: offline, net)" ;;
    esac
    # Leap 16.x publishes sha512 (not sha256) for installer images.
    sums=$(df_fetch "${base}${filename}.sha512" 2>/dev/null || true)
    if [[ -z $sums ]]; then
      sums=$(df_fetch "${base}${filename}.sha256" 2>/dev/null || true)
    fi
    [[ -n $sums ]] || df_die "cannot fetch openSUSE Leap checksum for $filename"
    read -r sha _filename _ <<<"$sums"
    [[ -n ${sha:-} ]] || df_die "cannot parse openSUSE Leap checksum"
    df_emit_check "$release" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
    ;;
  *)
    df_die "unsupported openSUSE variant: $variant (allowed: tumbleweed, leap)"
    ;;
esac
