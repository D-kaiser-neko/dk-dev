#!/usr/bin/env bash
#usage: dk which <name>
#desc: 解析工具名到可执行文件路径
#order: 25
#version: 0.2.0
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/_lib/tools.sh"
require jq "pkg install jq"

if [ $# -lt 1 ]; then
  echo "用法：dk which <name>" >&2
  echo "  <name> 可以是 id 或 alias" >&2
  exit 1
fi

if [ ! -f "$DK_INDEX" ]; then
  err "no index, run 'dk index'"
  exit 1
fi
if ! tool_exists "$1"; then
  err "unknown module: $1"
  exit 1
fi

id=$(get_tool_id "$1")
path=$(get_tool_field "$id" path)
if [ -z "$path" ]; then
  err "module '$id' has no path in index"
  exit 1
fi

full="$DK_ROOT/$path"
if [ ! -f "$full" ]; then
  err "entry missing: $path"
  echo "hint: dk build $id" >&2
  exit 1
fi

printf '%s\n' "$full"
