#!/usr/bin/env bash
#usage: dk edit <name>
#desc: 编辑工具对应的 module.json（支持 id / alias / source）
#order: 11
#version: 0.1.0
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"

if [ $# -lt 1 ]; then
  echo "用法：dk edit <name>" >&2
  echo "  <name> 可以是工具 id / alias / source 目录名" >&2
  echo "  编辑的是整个 source 的 module.json（可能含多个工具）" >&2
  exit 1
fi

name="$1"
INDEX="$DK_ROOT/modules.json"
source_name=""

# 1. 通过索引找（tool id 或 alias）
if [ -f "$INDEX" ] && command -v jq >/dev/null 2>&1; then
  id=$(jq -r --arg n "$name" '.alias_index[$n] // empty' "$INDEX" 2>/dev/null || echo "")
  if [ -n "$id" ]; then
    source_name=$(jq -r --arg id "$id" '.tools[$id].source // empty' "$INDEX" 2>/dev/null || echo "")
  fi
fi

# 2. 索引找不到时，直接当 source 名
if [ -z "$source_name" ]; then
  if [ -d "$DK_ROOT/source-code/$name" ] && [ -f "$DK_ROOT/source-code/$name/module.json" ]; then
    source_name="$name"
  fi
fi

if [ -z "$source_name" ]; then
  echo "error: 找不到对应的 source: $name" >&2
  echo "hint: dk list 查看可用工具，或直接指定 source：dk module edit <source>" >&2
  exit 1
fi

exec "$DK_ROOT/main/module/edit.sh" "$source_name"