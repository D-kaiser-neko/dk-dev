#!/usr/bin/env bash
#usage: dk index [--check-only]
#desc: 重建 modules.json（含别名与保留字冲突检查）
#order: 20
#version: 0.2.0
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
require jq "pkg install jq"

CHECK_ONLY=0
for arg in "$@"; do
  case "$arg" in
    --check-only) CHECK_ONLY=1 ;;
    -h|--help)
      echo "用法：dk index [--check-only]"
      echo "  --check-only  只做冲突/一致性校验，不写 modules.json"
      exit 0
      ;;
    *) err "index: unknown arg: $arg"; exit 1 ;;
  esac
done

# ─── 1. 扫描 source-code/*/module.json ───
shopt -s nullglob
module_files=("$DK_ROOT"/source-code/*/module.json)
shopt -u nullglob

if [ ${#module_files[@]} -eq 0 ]; then
  if [ "$CHECK_ONLY" = "1" ]; then
    exit 0
  fi
  jq -n --arg ts "$(date -Iseconds)" \
    '{generated_at: $ts, tools: {}, alias_index: {}}' > "$DK_ROOT/modules.json.tmp"
  mv "$DK_ROOT/modules.json.tmp" "$DK_ROOT/modules.json"
  echo "index generated (empty): $DK_ROOT/modules.json"
  exit 0
fi

# ─── 2. 一次 jq -s 展开全部工具（source 名按文件序 zip）───
src_list=""
for f in "${module_files[@]}"; do
  d="${f%/module.json}"
  src_list+="${d##*/}"$'\n'
done

tools_json=$(jq -s --arg srcs "$src_list" '
  ($srcs | split("\n") | map(select(length > 0))) as $names |
  [ to_entries[] | .key as $i | .value | to_entries[] |
    .value + {id: .key, source: $names[$i]} ]
' "${module_files[@]}")

# ─── 3. 保留字集合 = main/*.sh 名 + main/*/ 目录名（排除 _*）───
reserved=""
for f in "$DK_ROOT"/main/*.sh "$DK_ROOT"/main/*/; do
  [ -e "$f" ] || continue
  if [ -d "$f" ]; then
    name="${f%/}"
    name="${name##*/}"
  else
    name="${f##*/}"
    name="${name%.sh}"
  fi
  case "$name" in _*) continue ;; esac
  reserved+="$name"$'\n'
done

# ─── 4. 冲突检查（alias 全局唯一 / 不撞保留字 / id 合法）───
conflicts=$(printf '%s' "$tools_json" | jq -r --arg reserved "$reserved" '
  ($reserved | split("\n") | map(select(length > 0))) as $res |
  [ .[] | .id as $o |
    ([{name: $o, owner: $o}] + ((.aliases // []) | map({name: ., owner: $o}))) ]
  | flatten | unique |
  ( group_by(.name) | map(select(length > 1)) | .[] |
    "alias\t\(.[0].name)\t\([.[].owner] | unique | join(","))" ),
  ( .[] | select(.name as $n | $res | index($n)) |
    "reserved\t\(.name)\t\(.owner)" )
')

badids=$(printf '%s' "$tools_json" | jq -r '
  .[] | select(.id | test("^[a-z0-9._-]+$") | not) |
  "badid\t\(.id)\t\(.source)"
')

# ─── 5. meta.json name 与物理名一致性 ───
meta_files=()
meta_names=""
for f in "$DK_ROOT"/main/*/meta.json "$DK_ROOT"/main/*/*.meta.json; do
  [ -f "$f" ] || continue
  d="${f%/*}"
  d="${d##*/}"
  case "$d" in _*) continue ;; esac
  base="${f##*/}"
  if [ "$base" = "meta.json" ]; then
    expect="$d"
  else
    expect="${base%.meta.json}"
  fi
  meta_files+=("$f")
  meta_names+="$expect"$'\n'
done

meta_bad=""
if [ ${#meta_files[@]} -gt 0 ]; then
  meta_bad=$(jq -s -r --arg names "$meta_names" '
    ($names | split("\n") | map(select(length > 0))) as $ns |
    to_entries[] | select(.value.name != $ns[.key]) |
    "name\t\($ns[.key])\t\(.value.name // "<missing>")"
  ' "${meta_files[@]}")
fi

if [ -n "$conflicts" ] || [ -n "$badids" ] || [ -n "$meta_bad" ]; then
  {
    echo "error: index 校验失败"
    echo ""
    while IFS=$'\t' read -r kind a b; do
      [ -z "$kind" ] && continue
      case "$kind" in
        alias)
          echo "  alias conflict: \"$a\""
          IFS=',' read -ra owners <<< "$b"
          for o in "${owners[@]}"; do
            src=$(printf '%s' "$tools_json" | jq -r --arg id "$o" '.[] | select(.id == $id) | .source' | head -1)
            echo "    claimed by: $o (source: $src)"
          done
          ;;
        reserved)
          echo "  reserved name conflict: \"$a\"（内置保留字，claimed by: $b）"
          ;;
        badid)
          echo "  invalid id: \"$a\"（只允许小写字母/数字/-/_/.，source: $b）"
          ;;
        name)
          echo "  meta name mismatch: 物理名 \"$a\" ≠ meta.name \"$b\""
          ;;
      esac
    done <<< "$conflicts"$'\n'"$badids"$'\n'"$meta_bad"
    echo ""
    echo "fix: 改掉冲突项后重试 'dk index'"
    echo "aborted: modules.json unchanged."
  } >&2
  exit 1
fi

if [ "$CHECK_ONLY" = "1" ]; then
  exit 0
fi

# ─── 6. 生成 modules.json（稳定契约），原子写入 ───
jq -n --arg ts "$(date -Iseconds)" --argjson tools "$tools_json" '
  {
    generated_at: $ts,
    tools: ($tools | map({
      key: .id,
      value: {
        path: "modules/\(.id)/\(.entry)",
        version: .version,
        type: .type,
        description: (.description // ""),
        aliases: (.aliases // []),
        source: .source
      }
    }) | from_entries),
    alias_index: ([$tools[] | .id as $o |
      (([$o] + (.aliases // [])) | map({key: ., value: $o}))]
      | flatten | from_entries)
  }
' > "$DK_ROOT/modules.json.tmp"
mv "$DK_ROOT/modules.json.tmp" "$DK_ROOT/modules.json"

echo "index generated: $DK_ROOT/modules.json"
echo "  tools: $(printf '%s' "$tools_json" | jq 'length')"
