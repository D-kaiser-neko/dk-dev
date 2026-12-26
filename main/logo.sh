#!/usr/bin/env bash
#usage: dk logo
#desc: 显示本帮助信息
#order: 999
#version: 0.1.3
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"

# ─── 收集要展示的文件 ───
files=()
for f in "$DK_ROOT"/main/*.sh; do
  [ -f "$f" ] || continue
  name="${f##*/}"
  name="${name%.sh}"
  case "$name" in _*) continue ;; esac
  files+=("$f")
done
for f in "$DK_ROOT"/main/*/help.sh; do
  [ -f "$f" ] || continue
  d="${f%/help.sh}"
  d="${d##*/}"
  case "$d" in _*) continue ;; esac
  files+=("$f")
done

# ─── 一次 awk 提取全部 metadata ───
# 输出：order<TAB>usage<TAB>desc<TAB>is_group<TAB>name
meta=$(awk '
  function trim(s) {
    sub(/^[ \t]+/, "", s)
    sub(/[ \t\r]+$/, "", s)
    return s
  }
  function flush(   u) {
    if (cur_file == "" || cur_desc == "") return
    u = (cur_usage == "" ? cur_default_usage : cur_usage)
    printf "%s\t%s\t%s\t%d\t%s\n", cur_order, u, cur_desc, cur_is_group, cur_name
  }
  FNR == 1 {
    flush()
    cur_file = FILENAME
    cur_is_group = (FILENAME ~ /\/help\.sh$/)
    cur_name = FILENAME
    if (cur_is_group) {
      sub(/\/help\.sh$/, "", cur_name)
      sub(/^.*\//, "", cur_name)
      cur_default_usage = "dk " cur_name " <subcommand>"
    } else {
      sub(/^.*\//, "", cur_name)
      sub(/\.sh$/, "", cur_name)
      cur_default_usage = "dk " cur_name
    }
    cur_usage = ""
    cur_desc = ""
    cur_order = 999
  }
  FNR > 15 { next }
  /^#usage:/ { cur_usage = trim(substr($0, 8)) }
  /^#desc:/  { cur_desc  = trim(substr($0, 7)) }
  /^#order:/ { cur_order = trim(substr($0, 8)) + 0 }
  END { flush() }
' "${files[@]}")

# ─── 分组：拼接子命令（纯 bash，0 fork）───
entries=$(mktemp)
trap 'rm -f "$entries"' EXIT

while IFS=$'\t' read -r order usage desc is_group name; do
  [ -z "$order" ] && continue

  if [ "$is_group" = "1" ]; then
    subs=""
    shopt -s nullglob
    for sf in "$DK_ROOT/main/$name"/*.sh; do
      [ -f "$sf" ] || continue
      sb="${sf##*/}"
      sb="${sb%.sh}"
      [ "$sb" = "help" ] && continue
      case "$sb" in _*) continue ;; esac

      # 读子命令的 #desc:（bash 内建，无 fork）
      sd=""
      n=0
      while IFS= read -r line; do
        n=$((n+1))
        [ $n -gt 15 ] && break
        if [[ "$line" == "#desc:"* ]]; then
          sd="${line#\#desc:}"
          sd="${sd#"${sd%%[![:space:]]*}"}"
          sd="${sd%"${sd##*[![:space:]]}"}"
          break
        fi
      done < "$sf"
      [ -n "$sd" ] && subs="${subs:+$subs, }$sb"
    done
    shopt -u nullglob
    [ -n "$subs" ] && desc="$desc ($subs)"
  fi

  printf '%s\t%s\t%s\n' "$order" "$usage" "$desc" >> "$entries"
done <<< "$meta"

# ─── 排序 ───
sorted=$(sort -n -k1,1 "$entries")

# ─── 计算最大 usage 宽度（纯 ASCII，字符数=显示宽度）───
max_w=20
while IFS=$'\t' read -r _ usage _; do
  w=${#usage}
  [ "$w" -gt "$max_w" ] && max_w=$w
done <<< "$sorted"
max_w=$((max_w + 2))

# ─── 渲染 logo ───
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

VERSION=$(awk 'FNR<=15 && /^#version:/ { v=substr($0,10); sub(/^[ \t]+/,"",v); sub(/[ \t\r]+$/,"",v); print v; exit }' "$DK_ROOT/main/logo.sh")
[ -z "$VERSION" ] && VERSION="unknown"

echo ""
printf '  %sTermux 模块化工具调度器  v%s%s\n' "$C_DIM" "$VERSION" "$C_RESET"
echo ""
printf '  %s仓库地址：%s%shttps://github.com/D-kaiser-neko/dk-dev%s\n' \
  "$C_GRAY" "$C_RESET" "$C_LINK" "$C_RESET"
echo ""

printf '  %s用法：%s\n' "$C_BOLD$C_CYAN" "$C_RESET"

while IFS=$'\t' read -r _ usage desc; do
  [ -z "$usage" ] && continue
  printf '  %s%-*s%s %s%s%s\n' \
    "$C_BOLD" "$max_w" "$usage" "$C_RESET" \
    "$C_DIM" "$desc" "$C_RESET"
done <<< "$sorted"

echo ""
printf '  %s文档：%s%s%s/docs/AI初始化提示.md%s\n' \
  "$C_GRAY" "$C_RESET" "$C_LINK" "$DK_ROOT" "$C_RESET"

if [ -f "$DK_ROOT/dev" ]; then
  echo ""
  printf '  %s⚠ 当前为开发者模式（检测到 dev 文件），dk update 将跳过远程更新%s\n' \
    "$C_YELLOW" "$C_RESET"
fi