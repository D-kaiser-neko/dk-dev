#!/usr/bin/env bash
#usage: dk <name> [args...]
#desc: 调用工具（支持 id 或别名，参数原样透传）
#order: 0
#version: 0.2.0
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/_lib/tools.sh"
require jq "pkg install jq"

if [ $# -lt 1 ]; then
  echo "用法：dk <工具> [参数...]" >&2
  exit 1
fi

name="$1"
shift

if [ ! -f "$DK_INDEX" ]; then
  err "no index, run 'dk index'"
  exit 1
fi
if ! tool_exists "$name"; then
  err "unknown module: $name"
  echo "hint: run 'dk list' to see available modules" >&2
  exit 1
fi

id=$(get_tool_id "$name")
IFS=$'\t' read -r path type < <(jq -r --arg id "$id" '.tools[$id] | [.path, .type] | @tsv' "$DK_INDEX")

if [ -z "$path" ]; then
  err "module '$id' has no path in index"
  echo "hint: run 'dk index' to regenerate" >&2
  exit 1
fi

full="$DK_ROOT/$path"
if [ ! -f "$full" ]; then
  err "entry missing: $path"
  echo "hint: run 'dk build $id'" >&2
  exit 1
fi

[ -x "$full" ] || chmod +x "$full" 2>/dev/null || true

case "$type" in
  python)
    require python3 "pkg install python"
    exec python3 "$full" "$@"
    ;;
  shell)
    exec bash "$full" "$@"
    ;;
  *)
    exec "$full" "$@"
    ;;
esac
