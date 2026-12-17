#!/usr/bin/env bash
#usage: dk logo
#desc: 显示本帮助信息
#order: 999
#version: 0.1.0
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"
source "$DK_ROOT/main/_common.sh"

# 提取头部字段
extract_meta() {
  local file="$1" key="$2"
  sed -n "s/^#${key}:[[:space:]]*//p" "$file" | tr -d '\r' | head -n 1
}

# ─── ASCII logo：figlet -f slant ───
render_logo() {
  if command -v figlet >/dev/null 2>&1; then
    local line n=0
    while IFS= read -r line; do
      case $((n % 3)) in
        0) printf '%s%s%s\n' "$C_CYAN" "$line" "$C_RESET" ;;
        1) printf '%s%s%s\n' "$C_SKY"  "$line" "$C_RESET" ;;
        2) printf '%s%s%s\n' "$C_BLUE" "$line" "$C_RESET" ;;
      esac
      n=$((n + 1))
    done < <(figlet -f slant -w 120 "D-kaiser-dev")
  else
    printf '%s  D-kaiser-dev%s\n' "$C_CYAN" "$C_RESET"
    printf '%s  （安装 figlet 可显示完整字符画：pkg install figlet）%s\n' \
      "$C_DIM" "$C_RESET"
  fi
}

render_logo

VERSION=$(extract_meta "$DK_ROOT/main/logo.sh" version)
[ -z "$VERSION" ] && VERSION="unknown"

echo ""
printf '  %sTermux 模块化工具调度器  v%s%s\n' "$C_DIM" "$VERSION" "$C_RESET"
echo ""
printf '  %s仓库地址：%s%shttps://github.com/D-kaiser-neko/dk-dev%s\n' \
  "$C_GRAY" "$C_RESET" "$C_LINK" "$C_RESET"
echo ""

# ─── 动态用法 ───
printf '  %s用法：%s\n' "$C_BOLD$C_CYAN" "$C_RESET"

entries=$(mktemp)
trap 'rm -f "$entries"' EXIT

max_w=20
for f in "$DK_ROOT"/main/*.sh; do
  [ -f "$f" ] || continue
  name=$(basename "$f" .sh)
  case "$name" in
    _*) continue ;;
  esac

  usage=$(extract_meta "$f" usage)
  desc=$(extract_meta "$f" desc)
  order=$(extract_meta "$f" order)

  [ -z "$desc" ] && continue
  [ -z "$usage" ] && usage="dk $name"
  [ -z "$order" ] && order=999

  w=$(dwidth "$usage")
  [ "$w" -gt "$max_w" ] && max_w=$w

  printf '%s\t%s\t%s\n' "$order" "$usage" "$desc" >> "$entries"
done

max_w=$((max_w + 2))

sort -n -k1,1 "$entries" | while IFS=$'\t' read -r order usage desc; do
  printf '  %s%s%s %s%s%s\n' \
    "$C_BOLD" "$(pad "$usage" "$max_w")" "$C_RESET" \
    "$C_DIM" "$desc" "$C_RESET"
done

echo ""
printf '  %s文档：%s%s%s/docs/AI初始化提示.md%s\n' \
  "$C_GRAY" "$C_RESET" "$C_LINK" "$DK_ROOT" "$C_RESET"

if [ -f "$DK_ROOT/dev" ]; then
  echo ""
  printf '  %s⚠ 当前为开发者模式（检测到 dev 文件），dk update 将跳过远程更新%s\n' \
    "$C_YELLOW" "$C_RESET"
fi