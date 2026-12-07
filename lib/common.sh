#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# distrofetch — shared helpers for the orchestrator and distro drivers.
# jq is used for every JSON operation. Plain text (HTML, checksum files, curl
# progress output) is handled with standard text tools.

DF_USER_AGENT=${DF_USER_AGENT:-"distrofetch/1.0 (+https://github.com/nurefexc/distrofetch)"}

df_timestamp() { date -u +%Y-%m-%dT%H:%M:%SZ; }

df_log() { printf '[%s] %s\n' "$(df_timestamp)" "$*" >&2; }
df_warn() { printf '[%s] WARN: %s\n' "$(df_timestamp)" "$*" >&2; }
df_die() { df_log "ERROR: $*"; exit 1; }

# Expand a leading ~ in a configured path.
df_expand_path() {
  local path=${1:-}
  printf '%s\n' "${path/#\~/$HOME}"
}

# Atomic JSON write: write a temporary file in the same directory, then rename.
df_json_atomic() {
  local dest=$1 tmp="${1}.tmp.$$"
  cat >"$tmp" || return 1
  mv -f "$tmp" "$dest" || { rm -f "$tmp"; return 1; }
}

# Apply a jq filter to a JSON file with an atomic replace.
# Usage: df_jq_update <file> <filter> [jq options...]
# jq options must precede the filter: jq [options] filter file
df_jq_update() {
  local dest=$1 filter=$2
  shift 2
  local tmp="${dest}.tmp.$$"
  if jq "$@" "$filter" "$dest" >"$tmp"; then
    mv -f "$tmp" "$dest" || { rm -f "$tmp"; return 1; }
  else
    rm -f "$tmp"
    return 1
  fi
}

# Content-Length from an HTTP HEAD request (follows redirects).
# Returns 0 when the server does not report a size.
df_http_content_length() {
  local url=$1 len
  len=$(curl -sSIL --connect-timeout 15 --max-time 25 -A "$DF_USER_AGENT" "$url" 2>/dev/null |
    awk 'tolower($1)=="content-length:" { gsub(/\r/, "", $2); v=$2 } END { print (v == "" ? 0 : v) }')
  [[ $len =~ ^[0-9]+$ ]] || len=0
  printf '%s\n' "$len"
}

# Free space in MiB on the filesystem holding the given directory.
df_free_mb() { df -Pm -- "$1" 2>/dev/null | awk 'NR==2 { print $4 + 0 }'; }

# Percentage -> integer bytes (when the total size is known).
df_scale_bytes() {
  awk -v p="${1:-0}" -v t="${2:-0}" 'BEGIN { if (t <= 0) { print 0; exit } printf "%.0f\n", t * p / 100 }'
}

# Human-readable byte count (logging only).
df_human_bytes() {
  awk -v b="${1:-0}" 'BEGIN {
    if (b >= 1073741824) printf "%.2f GiB", b/1073741824
    else if (b >= 1048576) printf "%.1f MiB", b/1048576
    else printf "%d B", b
  }'
}

# Retrying, redirect-following HTTP fetch for text resources (listings, checksums).
df_fetch() {
  curl -fsSL --retry 2 --retry-delay 1 --connect-timeout 20 --max-time 60 \
    -A "$DF_USER_AGENT" "$1"
}

# Highest version from stdin (one version per line).
df_latest_version() { sort -V | tail -n 1; }

# Validate a driver check result. Requires all four fields and a hex checksum (MD5/SHA-256/SHA-512).
df_validate_check_json() {
  jq -e '
    (.version // "") != "" and
    (.filename // "") != "" and
    (.url // "") != "" and
    (((.sha256 // .checksum // "")) | test("^[0-9a-fA-F]{32}$|^[0-9a-fA-F]{64}$|^[0-9a-fA-F]{128}$"))
  ' >/dev/null 2>&1
}

# Uniform driver output: validate, then write JSON to stdout.
# Usage: df_emit_check <version> <filename> <url> <checksum> [extra_json]
df_emit_check() {
  local json extra
  json=$(jq -n \
    --arg version "${1:-}" --arg filename "${2:-}" \
    --arg url "${3:-}" --arg sha256 "${4:-}" \
    '{version: $version, filename: $filename, url: $url, sha256: $sha256}') || return 1
  extra=${5:-}
  if [[ -n $extra ]]; then
    json=$(jq -n --argjson base "$json" --argjson extra "$extra" '$base + $extra') || return 1
  fi
  if ! df_validate_check_json <<<"$json"; then
    df_die "invalid check result: $json"
  fi
  printf '%s\n' "$json"
}

# Check that a distro parameter contains only safe characters.
df_safe_param() { [[ ${1:-} =~ ^[A-Za-z0-9._+-]+$ ]]; }

# Extract a SHA256 from checksum text, matching the requested filename.
# Handles "hash  file", "hash *file", tab-separated, and "# SHA256" sections.
# stdin = checksum file; $1 = filename to match.
df_sha_from_text() {
  awk -v f="${1:-}" '
    /^[[:space:]]*#/ { next }
    NF >= 2 {
      for (i = 1; i <= NF; i++) {
        token = $i
        gsub(/^\*/, "", token)
        if (token == f) {
          for (j = 1; j <= NF; j++)
            if (length($j) == 64 && $j ~ /^[0-9a-fA-F]+$/) { print tolower($j); exit }
        }
      }
    }
  '
}
