#!/usr/bin/env bash
#usage: dk module [source]
#desc: 交互式编辑模块清单（模板 → module.json）
#order: 35
#version: 0.1.0
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"
source "$DK_ROOT/main/_common.sh"

usage() {
  cat <<'EOF'
用法：dk module [source]

  source   source-code/ 下的目录名；省略则交互选择

流程：
  1. 选择 source 目录（已有或新建）
  2. 生成模板，用 $EDITOR 打开
  3. 保存后解析为 JSON 并校验必填项
  4. 调用 dk index --check-only 检查 alias / 保留字冲突
  5. 通过则写入 source-code/<source>/module.json

模板格式（每块一个工具）：
  # 工具 1
  name: binde
  alias: binde解包, 解包
  version: 0.1.0
  type: go
  entry: binde
  subpath:
  description: binde 二进制解包工具

  必填：name / version / type / entry
  type 取值：go / c / rust / python / shell / binary
  alias 用英文逗号分隔
EOF
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
esac

# ─── 1. 选择 source 目录 ───
if [ $# -ge 1 ]; then
  source_name="$1"
else
  mapfile -t sources < <(
    find "$DK_ROOT/source-code" -maxdepth 1 -mindepth 1 -type d -printf '%f\n' 2>/dev/null | sort
  )
  source_name=""
  if [ ${#sources[@]} -gt 0 ] && command -v fzf >/dev/null 2>&1; then
    source_name=$(printf '%s\n' "${sources[@]}" \
      | fzf --prompt="source 目录（Esc 输入新的）> " --height 40%) || source_name=""
  fi
  if [ -z "$source_name" ]; then
    read -r -p "source 目录名（source-code/ 下）: " source_name || true
  fi
fi
[ -z "${source_name:-}" ] && { echo "已取消"; exit 1; }

source_dir="$DK_ROOT/source-code/$source_name"
module_json="$source_dir/module.json"

# ─── 2. 选择编辑器 ───
EDITOR_BIN="${VISUAL:-${EDITOR:-}}"
if [ -z "$EDITOR_BIN" ]; then
  for c in nano vim vi; do
    if command -v "$c" >/dev/null 2>&1; then
      EDITOR_BIN="$c"
      break
    fi
  done
fi
[ -z "$EDITOR_BIN" ] && { echo "error: 未找到可用编辑器，请设置 \$EDITOR" >&2; exit 1; }

# ─── 3. 生成模板（不填充对齐）───
emit_block() {
  printf 'name: %s\n'        "$1"
  printf 'alias: %s\n'       "$2"
  printf 'version: %s\n'     "$3"
  printf 'type: %s\n'        "$4"
  printf 'entry: %s\n'       "$5"
  printf 'subpath: %s\n'     "$6"
  printf 'description: %s\n' "$7"
}

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

if [ -f "$module_json" ]; then
  raw=$(mktemp)
  jq -r '
    to_entries[] |
    [
      .key,
      ((.value.aliases // []) | join(", ")),
      (.value.version // "0.1.0"),
      (.value.type // ""),
      (.value.entry // ""),
      (.value.subpath // ""),
      (.value.description // "")
    ] | @tsv
  ' "$module_json" > "$raw"

  : > "$tmp"
  n=0
  while IFS=$'\t' read -r id aliases ver t e sp desc; do
    n=$((n + 1))
    [ $n -gt 1 ] && echo "" >> "$tmp"
    echo "# 工具 $n" >> "$tmp"
    emit_block "$id" "$aliases" "$ver" "$t" "$e" "$sp" "$desc" >> "$tmp"
  done < "$raw"
  rm -f "$raw"
else
  echo ""
  echo "新建 source-code/$source_name/module.json"
  echo ""
  read -r -p "工具 id (name): " tool_name || true
  [ -z "$tool_name" ] && { echo "已取消"; exit 1; }

  tool_type=""
  if command -v fzf >/dev/null 2>&1; then
    tool_type=$(printf '%s\n' go c rust python shell binary \
      | fzf --prompt="type> " --height 20%) || tool_type=""
  fi
  if [ -z "$tool_type" ]; then
    read -r -p "type (go/c/rust/python/shell/binary): " tool_type || true
  fi

  tool_entry=""
  if [ -d "$source_dir" ]; then
    mapfile -t files < <(
      find "$source_dir" -maxdepth 2 -type f -printf '%P\n' 2>/dev/null | sort
    )
    if [ ${#files[@]} -gt 0 ] && command -v fzf >/dev/null 2>&1; then
      tool_entry=$(printf '%s\n' "${files[@]}" \
        | fzf --prompt="entry（相对 source 路径）> " --height 40%) || tool_entry=""
    fi
  fi
  if [ -z "$tool_entry" ]; then
    read -r -p "entry（产物文件名）: " tool_entry || true
  fi

  tool_subpath=""
  if [ -d "$source_dir" ]; then
    mapfile -t dirs < <(
      find "$source_dir" -maxdepth 1 -mindepth 1 -type d -printf '%f\n' 2>/dev/null | sort
    )
    if [ ${#dirs[@]} -gt 0 ] && command -v fzf >/dev/null 2>&1; then
      tool_subpath=$(printf '%s\n' "${dirs[@]}" \
        | fzf --prompt="subpath（Esc 跳过）> " --height 40%) || tool_subpath=""
    fi
  fi

  {
    echo "# 工具 1"
    emit_block "$tool_name" "" "0.1.0" "$tool_type" "$tool_entry" "$tool_subpath" ""
  } > "$tmp"
fi

# ─── 4. 打开编辑器 ───
"$EDITOR_BIN" "$tmp"

# ─── 5. 解析模板 → JSON ───
parsed_json=$(awk '
  function esc(s) {
    gsub(/\\/, "\\\\", s)
    gsub(/"/, "\\\"", s)
    gsub(/\t/, "\\t", s)
    gsub(/\r/, "", s)
    return s
  }
  function reset() {
    name = ""; alias = ""; version = "0.1.0"
    type = ""; entry = ""; subpath = ""; description = ""
  }
  function emit(  i, n, arr, sep) {
    if (name == "") return
    if (!first) printf ",\n"
    first = 0
    printf "  \"%s\": {\n", esc(name)
    printf "    \"version\": \"%s\",\n", esc(version)
    printf "    \"type\": \"%s\",\n", esc(type)
    printf "    \"entry\": \"%s\"", esc(entry)
    if (subpath != "") printf ",\n    \"subpath\": \"%s\"", esc(subpath)
    if (alias != "") {
      n = split(alias, arr, ",")
      printf ",\n    \"aliases\": ["
      sep = ""
      for (i = 1; i <= n; i++) {
        gsub(/^[ \t]+|[ \t]+$/, "", arr[i])
        if (arr[i] == "") continue
        printf "%s\"%s\"", sep, esc(arr[i])
        sep = ", "
      }
      printf "]"
    }
    if (description != "") printf ",\n    \"description\": \"%s\"", esc(description)
    printf "\n  }"
    reset()
  }
  BEGIN { first = 1; printf "{\n"; reset() }
  /^#[ \t]*(工具|tool|Tool)/ { emit(); next }
  /^#/ { next }
  /^[ \t]*$/ { next }
  {
    pos = index($0, ":")
    if (pos == 0) next
    k = substr($0, 1, pos - 1)
    v = substr($0, pos + 1)
    gsub(/^[ \t]+|[ \t]+$/, "", k)
    gsub(/^[ \t]+|[ \t]+$/, "", v)
    if (k == "name") name = v
    else if (k == "alias" || k == "aliases") alias = v
    else if (k == "version") version = v
    else if (k == "type") type = v
    else if (k == "entry") entry = v
    else if (k == "subpath") subpath = v
    else if (k == "description" || k == "desc") description = v
  }
  END { emit(); printf "\n}\n" }
' "$tmp")

# ─── 6. 必填 / 合法性检查 ───
if ! echo "$parsed_json" | jq -e 'length > 0' >/dev/null 2>&1; then
  echo "error: 模板里没有解析出任何工具（是否漏了 # 工具 1 头？）" >&2
  exit 1
fi

missing=$(echo "$parsed_json" | jq -r '
  to_entries[] | select(
    (.value.version // "") == "" or
    (.value.type // "") == "" or
    (.value.entry // "") == ""
  ) | .key
')
if [ -n "$missing" ]; then
  echo "error: 以下工具缺少必填字段（version / type / entry）：" >&2
  echo "$missing" | sed 's/^/  - /' >&2
  exit 1
fi

bad_type=$(echo "$parsed_json" | jq -r '
  to_entries[] |
  select(.value.type | IN("go","c","rust","python","shell","binary") | not) |
  "  - \(.key): \(.value.type)"
')
if [ -n "$bad_type" ]; then
  echo "error: type 非法（只能是 go / c / rust / python / shell / binary）：" >&2
  echo "$bad_type" >&2
  exit 1
fi

# ─── 7. 写入 → 校验 → 失败恢复 ───
backup=""
if [ -f "$module_json" ]; then
  backup=$(mktemp)
  cp "$module_json" "$backup"
fi
mkdir -p "$source_dir"
echo "$parsed_json" > "$module_json"

check_err=""
if ! check_err=$("$DK_ROOT/main/index.sh" --check-only 2>&1); then
  echo "" >&2
  echo "error: 校验失败（冲突）" >&2
  echo "$check_err" | sed 's/^/  /' >&2
  if [ -n "$backup" ]; then
    cp "$backup" "$module_json"
    echo "已恢复原始 module.json" >&2
    rm -f "$backup"
  else
    rm -f "$module_json"
    echo "已删除新建的 module.json" >&2
  fi
  exit 1
fi
[ -n "$backup" ] && rm -f "$backup"

echo ""
echo "已写入 $module_json"
echo ""

# ─── 8. 重建索引 ───
echo "重建索引 ..."
"$DK_ROOT/main/index.sh" || true
echo ""
printf '%s完成%s — 下一步：%sdk build%s\n' "$C_GREEN" "$C_RESET" "$C_CYAN" "$C_RESET"