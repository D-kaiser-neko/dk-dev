#!/usr/bin/env bash
#usage: dk module auto [source]
#desc: 自动扫描目录并生成预填的 module.json（已存在则进编辑）
#order: 37
#version: 0.1.3
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/module/trans.sh"
source "$DK_ROOT/main/module/edit.sh"

if ! command -v jq >/dev/null 2>&1; then
  echo "error: jq is required. install: pkg install jq" >&2
  exit 1
fi

# ─── 定位 source ───
if [ $# -ge 1 ]; then
  source_name="$1"
else
  pwd_abs=$(pwd)
  prefix="$DK_ROOT/source-code/"
  if [[ "$pwd_abs" == "$prefix"* ]]; then
    rel="${pwd_abs#$prefix}"
    source_name="${rel%%/*}"
  else
    source_name=""
  fi
fi

if [ -z "${source_name:-}" ]; then
  echo "error: 请在 source-code/<source>/ 下运行，或指定 source 参数" >&2
  echo "用法：dk module auto [source]" >&2
  exit 1
fi

source_dir="$DK_ROOT/source-code/$source_name"
if [ ! -d "$source_dir" ]; then
  echo "error: source 目录不存在: $source_dir" >&2
  exit 1
fi

module_json="$source_dir/module.json"
if [ -f "$module_json" ]; then
  echo "module.json 已存在，进入编辑模式 ..." >&2
  edit_module_json "$source_name" "$module_json"
  exit $?
fi

# ─── 扫描：构建单元（go / rust / c）───
scan_build_unit() {
  local dir="$1" subpath="$2"
  local dname="${dir%/}"
  dname="${dname##*/}"
  local type="" entry="" id=""

  if [ -f "$dir/go.mod" ]; then
    type="go"
    local mod
    mod=$(grep -E '^module[[:space:]]+' "$dir/go.mod" 2>/dev/null | head -1 | sed 's/^module[[:space:]]*//; s/[[:space:]]*$//')
    if [ -n "$mod" ]; then id="${mod##*/}"; else id="$dname"; fi
    entry="$id"
  elif [ -f "$dir/Cargo.toml" ]; then
    type="rust"
    local pname
    pname=$(sed -n 's/^name[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "$dir/Cargo.toml" 2>/dev/null | head -1)
    if [ -n "$pname" ]; then id="$pname"; entry="$pname"; else id="$dname"; entry="$dname"; fi
  elif compgen -G "$dir/*.c" >/dev/null 2>&1; then
    type="c"
    local c_files=()
    mapfile -t c_files < <(compgen -G "$dir/*.c" 2>/dev/null || true)
    if [ ${#c_files[@]} -eq 1 ]; then
      id="${c_files[0]##*/}"; id="${id%.c}"; entry="$id"
    else
      id="$dname"; entry="$dname"
    fi
  fi

  [ -n "$type" ] || return 1
  printf '%s\t%s\t%s\t%s\n' "$id" "$type" "$entry" "$subpath"
}

# ─── 扫描：脚本（shell / python）───
scan_script() {
  local file="$1" subpath="$2"
  local fname="${file##*/}"
  local base="${fname%.*}"
  local ext="${fname##*.}"
  local type=""
  case "$ext" in
    sh) type="shell" ;;
    py) type="python" ;;
    *) return 1 ;;
  esac
  printf '%s\t%s\t%s\t%s\n' "$base" "$type" "$fname" "$subpath"
}

# ─── 扫描整个 source ───
scan_source() {
  local dir="$1" out="$2"
  local any=0

  # ① 根构建文件 → 单工具
  if [ -f "$dir/go.mod" ] || [ -f "$dir/Cargo.toml" ] || compgen -G "$dir/*.c" >/dev/null 2>&1; then
    scan_build_unit "$dir" "" >> "$out" && any=1
    return 0
  fi

  shopt -s nullglob
  # ② 顶层脚本 → 多工具
  local f
  for f in "$dir"/*.sh "$dir"/*.py; do
    [ -f "$f" ] || continue
    scan_script "$f" "" >> "$out" && any=1
  done

  # ③ 子目录工具集（构建单元 或 脚本）
  local d dname sf
  for d in "$dir"/*/; do
    [ -d "$d" ] || continue
    dname="${d%/}"
    dname="${dname##*/}"
    case "$dname" in
      .*|target|node_modules|__pycache__|build) continue ;;
    esac

    # 子目录有构建文件 → 构建单元
    if [ -f "$d/go.mod" ] || [ -f "$d/Cargo.toml" ] || compgen -G "$d/*.c" >/dev/null 2>&1; then
      scan_build_unit "$d" "$dname" >> "$out" && any=1
      continue
    fi

    # ★ 新增：子目录有脚本 → 脚本工具（subpath = 子目录名）
    for sf in "$d"*.sh "$d"*.py; do
      [ -f "$sf" ] || continue
      scan_script "$sf" "$dname" >> "$out" && any=1
    done
  done
  shopt -u nullglob

  return $((any == 0 ? 1 : 0))
}

# ─── 扫描 ───
scan_out=$(mktemp)
tmp_json=$(mktemp)
trap 'rm -f "$scan_out" "$tmp_json"' EXIT

if ! scan_source "$source_dir" "$scan_out" || [ ! -s "$scan_out" ]; then
  echo "error: 没有扫描到可构建的工具" >&2
  echo "hint: 检查 $source_dir 内容" >&2
  exit 1
fi

# ─── 组装预填 JSON ───
jq -Rn '
  [inputs | split("\t") | select(length >= 4 and .[0] != "") |
   {key: .[0], value: (
     {
       version: "0.0.1",
       type: .[1],
       entry: .[2],
       aliases: [],
       passthrough: true
     } + (if .[3] != "" then {subpath: .[3]} else {} end)
   )}
  ] | from_entries
' < "$scan_out" > "$tmp_json"

# ─── ★ 关键改动：新建场景 force_save=1 ───
edit_module_json "$source_name" "$tmp_json" 1