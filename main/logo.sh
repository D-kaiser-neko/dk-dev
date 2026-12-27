#!/usr/bin/env bash
#usage: dk logo
#desc: 显示本帮助信息
#order: 999
#version: 0.2.0
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/_lib/logo.sh"
source "$DK_ROOT/main/_lib/meta.sh"

show_logo

# ─── 元数据：扁平注释 + 目录 meta.json（目录优先）───
load_metas_from_comments
flat_metas="$_METAS_JSON"
load_metas
dir_metas="$_METAS_JSON"
_METAS_JSON=$(jq -s '.[0] * .[1]' <<< "$flat_metas"$'\n'"$dir_metas")

# 分组标记
declare -A IS_GROUP=()
while IFS= read -r g; do
  [ -z "$g" ] && continue
  IS_GROUP["$g"]=1
done < <(printf '%s' "$dir_metas" | jq -r 'keys[]')

VERSION=$(meta_field logo version)
[ -z "$VERSION" ] && VERSION="unknown"

echo ""
printf '  %sTermux 模块化工具调度器  v%s%s\n' "$C_DIM" "$VERSION" "$C_RESET"
echo ""
printf '  %s仓库地址：%s%shttps://github.com/D-kaiser-neko/dk-dev%s\n' \
  "$C_GRAY" "$C_RESET" "$C_LINK" "$C_RESET"
echo ""
printf '  %s用法：%s\n' "$C_BOLD$C_CYAN" "$C_RESET"

# ─── 一次 jq 输出排序后的行 ───
max_w=20
rows=$(printf '%s' "$_METAS_JSON" | jq -r '
  to_entries | sort_by(.value.order, .key) | .[] |
  [.key, (.value.usage // ("dk " + .key)), (.value.desc // "")] | @tsv
')
while IFS=$'\t' read -r _ usage _; do
  w=${#usage}
  [ "$w" -gt "$max_w" ] && max_w=$w
done <<< "$rows"
max_w=$((max_w + 2))

while IFS=$'\t' read -r name usage desc; do
  [ -z "$name" ] && continue
  # 分组折叠：动态列出有 desc 的子命令（排除 help）
  if [ -n "${IS_GROUP[$name]:-}" ]; then
    load_metas "$name"
    subs=$(printf '%s' "$_METAS_JSON" | jq -r '
      to_entries | sort_by(.value.order, .key) |
      map(select((.value.desc // "") != "") | .key) | join(", ")
    ')
    [ -n "$subs" ] && desc="$desc ($subs)"
  fi
  printf '  %s%-*s%s %s%s%s\n' \
    "$C_BOLD" "$max_w" "$usage" "$C_RESET" \
    "$C_DIM" "$desc" "$C_RESET"
done <<< "$rows"

echo ""
printf '  %s文档：%s%s%s/docs/AI初始化提示.md%s\n' \
  "$C_GRAY" "$C_RESET" "$C_LINK" "$DK_ROOT" "$C_RESET"

if [ -f "$DK_ROOT/dev" ]; then
  echo ""
  printf '  %s⚠ 当前为开发者模式（检测到 dev 文件），dk update 将跳过远程更新%s\n' \
    "$C_YELLOW" "$C_RESET"
fi
