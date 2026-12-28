#!/usr/bin/env bash
#usage: dk edit <name>
#desc: 编辑工具对应的 module.json（支持 id / alias / source）
#order: 11
#version: 0.2.0
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/_lib/tools.sh"

if [ $# -lt 1 ]; then
  echo "用法：dk edit <name>" >&2
  echo "  <name> 可以是工具 id / alias / source 目录名" >&2
  echo "  编辑的是整个 source 的 module.json（可能含多个工具）" >&2
  exit 1
fi

name="$1"
source_name=""

# 1. 通过索引找（tool id 或 alias）
if have jq && tool_exists "$name"; then
  id=$(get_tool_id "$name")
  source_name=$(get_tool_field "$id" source)
fi

# 2. 索引找不到时，直接当 source 名
if [ -z "$source_name" ]; then
  if [ -d "$DK_ROOT/source-code/$name" ] && [ -f "$DK_ROOT/source-code/$name/module.json" ]; then
    source_name="$name"
  fi
fi

if [ -z "$source_name" ]; then
  err "edit: 找不到对应的 source: $name"
  echo "hint: dk list 查看可用工具，或直接指定 source：dk module edit <source>" >&2
  exit 1
fi

exec bash "$DK_ROOT/main/module/edit.sh" "$source_name"
