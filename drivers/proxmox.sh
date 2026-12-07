#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Proxmox VE driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
params=${2:-'{}'}
arch=$(jq -r '.arch // "amd64"' <<<"$params")
[[ $arch == "amd64" ]] && arch="" # amd64 images have no arch suffix in name
[[ $arch == "arm64" ]] && arch="-arm64"
[[ $arch == "" || $arch == "-arm64" ]] || df_die "invalid Proxmox arch: $arch"

base="https://enterprise.proxmox.com/iso/"
sums=$(df_fetch "${base}SHA256SUMS") || df_die "cannot fetch Proxmox SHA256SUMS"
line=$(printf '%s\n' "$sums" | awk -v arch="$arch" '$2 ~ ("^proxmox-ve_[0-9.]+-[0-9]+" arch "\\.iso$") {print $1, $2}' | sort -V -k2 | tail -n 1)
[[ -n $line ]] || df_die "cannot find Proxmox VE ISO"
read -r sha filename <<<"$line"
version=$(printf '%s\n' "$filename" | sed -n 's/^proxmox-ve_\([0-9.]\+-[0-9]\+\).*/\1/p')
[[ -n $version ]] || df_die "cannot parse Proxmox version: $filename"
[[ $sha =~ ^[0-9a-fA-F]{64}$ ]] || df_die "invalid Proxmox SHA256"

df_emit_check "$version" "$filename" "${base}${filename}" "$(printf '%s' "$sha" | tr '[:upper:]' '[:lower:]')"
