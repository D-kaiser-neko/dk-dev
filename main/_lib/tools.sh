#!/usr/bin/env bash
# 内部库：modules.json 查询 API（无 UI 输出；错误走返回码或 err，展示由调用方负责）
# 依赖：jq；调用方先 source _lib/common.sh

DK_INDEX="$DK_ROOT/modules.json"

# tool_exists <name>：返回码（索引存在且 name 可解析）
tool_exists() {
  [ -f "$DK_INDEX" ] || return 1
  jq -e --arg n "$1" '.alias_index[$n] != null' "$DK_INDEX" >/dev/null 2>&1
}

# get_tool_id <name>：id/alias → canonical id；找不到 err + exit 1
get_tool_id() {
  if [ ! -f "$DK_INDEX" ]; then
    err "no index, run 'dk index'"
    exit 1
  fi
  local id
  id=$(jq -r --arg n "$1" '.alias_index[$n] // empty' "$DK_INDEX")
  if [ -z "$id" ]; then
    err "unknown module: $1"
    exit 1
  fi
  printf '%s\n' "$id"
}

# get_tool_field <id> <field>：path/version/type/description/source
get_tool_field() {
  jq -r --arg id "$1" --arg f "$2" '.tools[$id][$f] // empty' "$DK_INDEX"
}

# get_tool_path <name>：id/alias → $DK_ROOT/<path>（存在性由调用方校验）
get_tool_path() {
  local id path
  id=$(get_tool_id "$1")
  path=$(get_tool_field "$id" path)
  if [ -z "$path" ]; then
    err "module '$id' has no path in index"
    exit 1
  fi
  printf '%s\n' "$DK_ROOT/$path"
}

# list_tool_ids：输出所有 id（按 source,name 排序，换行分隔）
list_tool_ids() {
  jq -r '.tools | to_entries | sort_by(.value.source, .key) | .[].key' "$DK_INDEX"
}
