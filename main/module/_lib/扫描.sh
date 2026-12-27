#!/usr/bin/env bash
# 内部库：目录扫描（auto / create 复用）
# scan_build_unit <dir> <subpath> / scan_script <file> <subpath> / scan_source <dir> <out>
# 输出 TSV：id  type  entry  subpath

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

scan_source() {
  local dir="$1" out="$2"
  local any=0

  # ① 根构建文件 → 单工具
  if [ -f "$dir/go.mod" ] || [ -f "$dir/Cargo.toml" ] || compgen -G "$dir/*.c" >/dev/null 2>&1; then
    scan_build_unit "$dir" "" >> "$out" && any=1
    return 0
  fi

  shopt -s nullglob
  # ② 顶层脚本 → 多工具（无 subpath）
  local f
  for f in "$dir"/*.sh "$dir"/*.py; do
    [ -f "$f" ] || continue
    scan_script "$f" "" >> "$out" && any=1
  done

  # ③ 子目录：构建单元 或 脚本（subpath = 子目录名）
  local d dname sf
  for d in "$dir"/*/; do
    [ -d "$d" ] || continue
    dname="${d%/}"
    dname="${dname##*/}"
    case "$dname" in
      .*|target|node_modules|__pycache__|build) continue ;;
    esac

    if [ -f "$d/go.mod" ] || [ -f "$d/Cargo.toml" ] || compgen -G "$d/*.c" >/dev/null 2>&1; then
      scan_build_unit "$d" "$dname" >> "$out" && any=1
      continue
    fi

    for sf in "$d"*.sh "$d"*.py; do
      [ -f "$sf" ] || continue
      scan_script "$sf" "$dname" >> "$out" && any=1
    done
  done
  shopt -u nullglob

  return $((any == 0 ? 1 : 0))
}

# 扫描行 → 预填 JSON（version=0.0.1 / aliases=[] / passthrough=true / description=""）
scan_rows_to_json() {
  local rows_file="$1"
  jq -Rn '
    [inputs | split("\t") | select(length >= 4 and .[0] != "") |
     {key: .[0], value: (
       {
         version: "0.0.1",
         type: .[1],
         entry: .[2],
         aliases: [],
         passthrough: true,
         description: ""
       } + (if .[3] != "" then {subpath: .[3]} else {} end)
     )}
    ] | from_entries
  ' < "$rows_file"
}
