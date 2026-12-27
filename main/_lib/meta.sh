#!/usr/bin/env bash
# 内部库：命令元数据读取（meta.json 权威；扁平脚本头部注释兼容回退）
# 依赖：jq；调用方先 source _lib/common.sh
# 结果统一写入全局 _METAS_JSON：{ "<name>": {usage, desc, order, version}, ... }

_METAS_JSON="{}"

# load_metas            读 main/*/meta.json（目录命令 / 分组本身）
# load_metas <group>    读 main/<group>/*.meta.json（分组子命令，排除 help）
load_metas() {
  local group="${1:-}"
  local files=() f
  shopt -s nullglob
  if [ -n "$group" ]; then
    for f in "$DK_ROOT/main/$group"/*.meta.json; do
      [ "${f##*/}" = "help.meta.json" ] && continue
      files+=("$f")
    done
  else
    files=("$DK_ROOT"/main/*/meta.json)
  fi
  shopt -u nullglob
  if [ ${#files[@]} -eq 0 ]; then
    _METAS_JSON="{}"
    return 0
  fi
  _METAS_JSON=$(jq -s 'map({key: .name, value: del(.name)}) | from_entries' "${files[@]}")
}

# meta_field <id> <field>：从 _METAS_JSON 取字段
meta_field() {
  printf '%s' "$_METAS_JSON" | jq -r --arg id "$1" --arg f "$2" '.[$id][$f] // empty'
}

# 兼容回退：一次 awk 扫 main/*.sh 头部 #usage/#desc/#order/#version
load_metas_from_comments() {
  local files=() f name
  shopt -s nullglob
  for f in "$DK_ROOT"/main/*.sh; do
    name="${f##*/}"
    case "$name" in _*) continue ;; esac
    files+=("$f")
  done
  shopt -u nullglob
  if [ ${#files[@]} -eq 0 ]; then
    _METAS_JSON="{}"
    return 0
  fi
  _METAS_JSON=$(awk '
    function jesc(s) {
      gsub(/\\/, "\\\\", s)
      gsub(/"/, "\\\"", s)
      gsub(/\t/, " ", s)
      gsub(/\r/, "", s)
      return s
    }
    function trim(s) {
      sub(/^[ \t]+/, "", s)
      sub(/[ \t\r]+$/, "", s)
      return s
    }
    function flush() {
      if (name == "" || desc == "") return
      printf "%s\"%s\":{\"usage\":\"%s\",\"desc\":\"%s\",\"order\":%d,\"version\":\"%s\"}", \
        (first ? "" : ","), jesc(name), jesc(usage), jesc(desc), order, jesc(version)
      first = 0
    }
    BEGIN { printf "{"; first = 1 }
    FNR == 1 {
      flush()
      name = FILENAME
      sub(/^.*\//, "", name)
      sub(/\.sh$/, "", name)
      usage = ""; desc = ""; order = 999; version = ""
    }
    FNR > 15 { next }
    /^#usage:/   { usage   = trim(substr($0, 8)) }
    /^#desc:/    { desc    = trim(substr($0, 7)) }
    /^#order:/   { order   = trim(substr($0, 8)) + 0 }
    /^#version:/ { version = trim(substr($0, 10)) }
    END { flush(); printf "}\n" }
  ' "${files[@]}")
}
