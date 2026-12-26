#!/usr/bin/env bash
#usage: dk module <子命令>
#desc: 模块清单管理
#order: 35
#version: 0.1.0
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"

extract_meta() {
  local file="$1" key="$2"
  sed -n "s/^#${key}:[[:space:]]*//p" "$file" | tr -d '\r' | head -n 1
}

printf '\n  %s用法：%s%sdk module <子命令> [参数...]%s\n\n' \
  "$C_BOLD$C_CYAN" "$C_RESET" "$C_BOLD" "$C_RESET"

printf '  %s子命令：%s\n' "$C_BOLD$C_CYAN" "$C_RESET"

entries=$(mktemp)
trap 'rm -f "$entries"' EXIT

shopt -s nullglob
for f in "$DK_ROOT"/main/module/*.sh; do
  name=$(basename "$f" .sh)
  case "$name" in _*) continue ;; esac
  order=$(extract_meta "$f" order)
  desc=$(extract_meta "$f" desc)
  [ -z "$desc" ] && continue
  [ -z "$order" ] && order=999
  printf '%s\t%s\t%s\n' "$order" "$name" "$desc" >> "$entries"
done
shopt -u nullglob

if [ -s "$entries" ]; then
  max_w=10
  while IFS=$'\t' read -r _ name _; do
    w=${#name}
    [ "$w" -gt "$max_w" ] && max_w=$w
  done < "$entries"
  max_w=$((max_w + 2))

  sort -n -k1,1 "$entries" | while IFS=$'\t' read -r _ name desc; do
    printf '  %s%-*s%s %s%s%s\n' \
      "$C_BOLD" "$max_w" "$name" "$C_RESET" \
      "$C_DIM" "$desc" "$C_RESET"
  done
else
  printf '  %s（暂无子命令）%s\n' "$C_DIM" "$C_RESET"
fi

echo ""
printf '  %s提示：%s%sdk module help%s 可重复查看本帮助\n' \
  "$C_GRAY" "$C_RESET" "$C_CYAN" "$C_RESET"
echo ""