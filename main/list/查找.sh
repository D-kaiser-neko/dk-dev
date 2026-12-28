#!/usr/bin/env bash
# 内部函数：find_tools()（数据查询，无 UI 输出）
# 一次 jq 读全部工具行 → 全局 ROWS 数组（source/id/version/type/path/desc/aliases）

find_tools() {
  if [ ! -f "$DK_ROOT/modules.json" ]; then
    err "no index, run 'dk index'"
    exit 1
  fi
  # \x1f 非空白分隔符：空 description/aliases 字段不会错位
  mapfile -t ROWS < <(jq -r '
    .tools | to_entries | sort_by(.value.source, .key) | .[] |
    [ .value.source, .key, .value.version, .value.type, .value.path,
      (.value.description // ""), ((.value.aliases // []) | join(", ")) ] | join("\u001f")
  ' "$DK_ROOT/modules.json")
}
