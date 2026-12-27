#!/usr/bin/env bash
# 内部库：validate_module_json <file>（非空 / 必填 / type 合法 / id 合法）

validate_module_json() {
  local f="$1"

  if ! jq -e 'length > 0' "$f" >/dev/null 2>&1; then
    err "模板解析为空"
    return 1
  fi

  local missing
  missing=$(jq -r '
    to_entries[] |
    select((.value.version // "") == "" or (.value.type // "") == "" or (.value.entry // "") == "") |
    .key
  ' "$f")
  if [ -n "$missing" ]; then
    err "以下工具缺少必填字段（version / type / entry）："
    printf '%s\n' "$missing" | sed 's/^/  - /' >&2
    return 1
  fi

  local bad_type
  bad_type=$(jq -r '
    to_entries[] |
    select(.value.type | IN("go","c","rust","python","shell","binary") | not) |
    "  - \(.key): \(.value.type)"
  ' "$f")
  if [ -n "$bad_type" ]; then
    err "type 非法（只能是 go / c / rust / python / shell / binary）："
    printf '%s\n' "$bad_type" >&2
    return 1
  fi

  local bad_id
  bad_id=$(jq -r '
    to_entries[] | select(.key | test("^[a-z0-9._-]+$") | not) | "  - \(.key)"
  ' "$f")
  if [ -n "$bad_id" ]; then
    err "id 非法（只允许小写字母/数字/-/_/.）："
    printf '%s\n' "$bad_id" >&2
    return 1
  fi

  return 0
}
