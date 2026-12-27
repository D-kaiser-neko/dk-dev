#!/usr/bin/env bash
# 双模式：show_help()（dk module help 直接执行 / 被 main.sh source）

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/_lib/meta.sh"

show_help() {
  printf '\n  %s用法：%s%sdk module <subcommand> [参数...]%s\n\n' \
    "$C_BOLD$C_CYAN" "$C_RESET" "$C_BOLD" "$C_RESET"
  printf '  %s子命令：%s\n' "$C_BOLD$C_CYAN" "$C_RESET"

  load_metas module
  local rows max_w=10 name desc w
  rows=$(printf '%s' "$_METAS_JSON" | jq -r '
    to_entries | sort_by(.value.order, .key) | .[] |
    select((.value.desc // "") != "") |
    [.key, .value.desc] | @tsv
  ')

  if [ -n "$rows" ]; then
    while IFS=$'\t' read -r name _; do
      w=${#name}
      [ "$w" -gt "$max_w" ] && max_w=$w
    done <<< "$rows"
    max_w=$((max_w + 2))
    while IFS=$'\t' read -r name desc; do
      printf '  %s%-*s%s %s%s%s\n' \
        "$C_BOLD" "$max_w" "$name" "$C_RESET" \
        "$C_DIM" "$desc" "$C_RESET"
    done <<< "$rows"
  else
    printf '  %s（暂无子命令）%s\n' "$C_DIM" "$C_RESET"
  fi

  echo ""
  printf '  %s提示：%s%sdk module help%s 可重复查看本帮助\n' \
    "$C_GRAY" "$C_RESET" "$C_CYAN" "$C_RESET"
  echo ""
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  show_help
fi
