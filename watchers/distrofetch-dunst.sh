#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# dunstify progressbar watcher for distrofetch.
# Usage: ./watchers/distrofetch-dunst.sh [path to distrofetch]
# Environment: DUNST_TAG, DUNST_REPLACE_ID, DUNST_INTERVAL

set -uo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
CLI=${1:-"$SCRIPT_DIR/../distrofetch"}
TAG=${DUNST_TAG:-distrofetch}
REPLACE_ID=${DUNST_REPLACE_ID:-987654}
INTERVAL=${DUNST_INTERVAL:-1}

for cmd in jq dunstify; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "missing dependency: $cmd" >&2; exit 1; }
done
[[ -x $CLI ]] || { echo "not executable: $CLI" >&2; exit 1; }

saw_running=0
last_line=""

notify() {
  local title=$1 message=$2 percent=$3
  dunstify -r "$REPLACE_ID" -t 0 \
    -h "int:value:$percent" \
    -h "string:x-dunst-stack-tag:$TAG" \
    "$title" "$message" >/dev/null 2>&1 || true
}

while true; do
  raw=$("$CLI" --progress --json 2>/dev/null || true)

  if ! jq -e . >/dev/null 2>&1 <<<"$raw"; then
    sleep "$INTERVAL"
    continue
  fi

  running=$(jq -r '.running // false' <<<"$raw")

  if [[ $running == true ]]; then
    saw_running=1
    idx=$(jq -r '.overall.current_index // 0' <<<"$raw")
    total=$(jq -r '.overall.total_items // 0' <<<"$raw")
    percent=$(jq -r '.current_item.percent // .overall.percent // 0' <<<"$raw" | awk '{printf "%d", $1}')
    phase=$(jq -r '.current_item.phase // "checking"' <<<"$raw")
    name=$(jq -r '.current_item.name // .current_item.id // "?"' <<<"$raw")
    line="ISO $idx/$total · $name · $phase $percent%"

    # Same notification ID means the bar updates in place instead of spamming.
    if [[ $line != "$last_line" ]]; then
      notify "distrofetch — $idx/$total" "$name: $phase ($percent%)" "$percent"
      last_line=$line
    fi
  else
    if (( saw_running )); then
      err=$(jq -r '.last_error // empty' <<<"$raw")
      if [[ -n $err ]]; then
        notify "distrofetch — finished with errors" "$err" 100
      else
        notify "distrofetch — done" "All ISOs are up to date." 100
      fi
    fi
    exit 0
  fi

  sleep "$INTERVAL"
done
