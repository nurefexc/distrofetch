# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Bash completion for distrofetch

_distrofetch() {
  local cur prev opts cmds
  COMPREPLY=()
  cur="${COMP_WORDS[COMP_CWORD]}"
  prev="${COMP_WORDS[COMP_CWORD-1]}"
  cmds="run status list verify check remote-status check-config prune"
  opts="--progress --json --short --dry-run --only --dest --config --state --cache-dir --runtime-dir --verify-signature --signature-policy --gpg-keyring --yes --version -h --help"

  case "$prev" in
    --config|--state|--cache-dir|--runtime-dir|--gpg-keyring|--dest)
      COMPREPLY=( $(compgen -f -- "$cur") )
      return 0
      ;;
    --only)
      if command -v jq >/dev/null 2>&1; then
        local cfg="${DISTROFETCH_CONFIG:-$HOME/.config/distrofetch/config.json}"
        [[ -r "$cfg" ]] || cfg=""
        if [[ -n "$cfg" ]]; then
          local ids
          ids=$(jq -r '.targets[].id' "$cfg" 2>/dev/null)
          COMPREPLY=( $(compgen -W "$ids" -- "$cur") )
          return 0
        fi
      fi
      ;;
  esac

  if [[ "$cur" == -* ]]; then
    COMPREPLY=( $(compgen -W "$opts" -- "$cur") )
  else
    COMPREPLY=( $(compgen -W "$cmds $opts" -- "$cur") )
  fi
}
complete -F _distrofetch distrofetch
