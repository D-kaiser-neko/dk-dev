#!/usr/bin/env bash
#usage: dk info <id>
#desc: 查看单个工具的详细信息
#order: 12
#version: 0.2.0
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/_lib/tools.sh"
require jq "pkg install jq"

if [ $# -lt 1 ]; then
  echo "用法：dk info <id>" >&2
  echo "  <id> 可以是 id 或 alias" >&2
  exit 1
fi

if [ ! -f "$DK_INDEX" ]; then
  err "no index, run 'dk index'"
  exit 1
fi
if ! tool_exists "$1"; then
  err "unknown module: $1"
  echo "hint: dk list" >&2
  exit 1
fi

id=$(get_tool_id "$1")
# 用 \x1f（非空白 IFS）分隔，保留空字段（tab 属 IFS 空白会被合并导致错位）
IFS=$'\x1f' read -r path version type desc aliases source_dir < <(
  jq -r --arg id "$id" '
    .tools[$id] |
    [.path, .version, .type, (.description // ""),
     ((.aliases // []) | join(", ")), (.source // "")] | join("\u001f")
  ' "$DK_INDEX"
)

full="$DK_ROOT/$path"

if [ -f "$full" ]; then
  size=$(du -h "$full" 2>/dev/null | awk '{print $1}')
  mtime=$(date -r "$full" '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo "?")
  if [ -x "$full" ]; then perms="可执行"; else perms="不可执行"; fi
  status="${C_GREEN}ready${C_RESET}"
else
  size="—"; mtime="—"; perms="—"
  status="${C_YELLOW}needs_build${C_RESET}"
fi

emit() {
  local k="$1" v="$2" kp
  pad_to kp "$k" 12
  printf '  %s%s%s %s\n' "$C_DIM" "$kp" "$C_RESET" "$v"
}

echo ""
emit "ID"       "${C_BOLD}$id${C_RESET}"
emit "描述"     "${desc:-—}"
emit "版本"     "$version"
emit "类型"     "$type"
emit "别名"     "${aliases:-—}"
emit "来源"     "${source_dir:-—}"
emit "产物"     "$path"
emit "大小"     "$size"
emit "修改时间" "$mtime"
emit "权限"     "$perms"
emit "状态"     "$status"
echo ""
