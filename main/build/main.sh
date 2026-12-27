#!/usr/bin/env bash
# dk build：预检 → 收集 → 主循环 → 汇总 → 索引
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/build/_lib/progress.sh"
source "$DK_ROOT/main/build/_lib/build_tool.sh"
source "$DK_ROOT/main/build/_lib/clean_junk.sh"
require jq "pkg install jq"

FORCE=0
VERBOSE=0
TARGETS=()

for arg in "$@"; do
  case "$arg" in
    -f|--force) FORCE=1 ;;
    -v|--verbose) VERBOSE=1 ;;
    -h|--help)
      echo "用法：dk build [-f|--force] [-v|--verbose] [id...]"
      echo "  (无 id)       检查全部工具，编译版本变动或产物缺失的"
      echo "  <id>          仅检查/编译指定工具（可多个）"
      echo "  -f, --force   忽略版本，强制重编"
      echo "  -v, --verbose 显示编译输出（Rust 默认显示原生进度）"
      exit 0
      ;;
    -*) err "build: unknown option: $arg"; exit 1 ;;
    *) TARGETS+=("$arg") ;;
  esac
done

# ─── 1. 预检（冲突则不编译）───
bash "$DK_ROOT/main/index.sh" --check-only

# ─── 2. 一次 jq -s 收集工具列表 ───
shopt -s nullglob
module_files=("$DK_ROOT"/source-code/*/module.json)
shopt -u nullglob

if [ ${#module_files[@]} -eq 0 ]; then
  echo "没有找到 source-code/*/module.json"
  exit 0
fi

src_list=""
for f in "${module_files[@]}"; do
  d="${f%/module.json}"
  src_list+="${d##*/}"$'\n'
done

mapfile -t ALL_ROWS < <(jq -s -r --arg srcs "$src_list" '
  ($srcs | split("\n") | map(select(length > 0))) as $names |
  to_entries[] | .key as $i | .value | to_entries[] |
  [ $names[$i], .key, (.value.version // ""), (.value.type // ""),
    (.value.entry // ""), (.value.subpath // "") ] | @tsv
' "${module_files[@]}")

BUILD_ROWS=()
if [ ${#TARGETS[@]} -gt 0 ]; then
  for row in "${ALL_ROWS[@]}"; do
    IFS=$'\t' read -r _src id _rest <<< "$row"
    for t in "${TARGETS[@]}"; do
      if [ "$id" = "$t" ]; then
        BUILD_ROWS+=("$row")
        break
      fi
    done
  done
  for t in "${TARGETS[@]}"; do
    found=0
    for row in "${BUILD_ROWS[@]}"; do
      IFS=$'\t' read -r _src id _rest <<< "$row"
      [ "$id" = "$t" ] && { found=1; break; }
    done
    [ "$found" = "0" ] && warn "build: 未找到工具 id: $t"
  done
else
  BUILD_ROWS=("${ALL_ROWS[@]}")
fi

total=${#BUILD_ROWS[@]}
if [ "$total" -eq 0 ]; then
  err "build: 没有匹配的工具"
  exit 1
fi

mkdir -p "$DK_ROOT/modules"

# ─── 3. 缓存索引版本（避免循环内逐工具 jq）───
INDEX="$DK_ROOT/modules.json"
declare -A IDX_VER=()
if [ -f "$INDEX" ]; then
  while IFS=$'\t' read -r _id _ver; do
    [ -z "$_id" ] && continue
    IDX_VER["$_id"]="$_ver"
  done < <(jq -r '.tools | to_entries[] | "\(.key)\t\(.value.version)"' "$INDEX")
fi

# ─── 4. 主循环 ───
success=0
skipped=0
failed=0
cur=0

echo ""
printf '  %s╭─ dk build%s\n' "$C_DIM" "$C_RESET"
printf '  %s│%s 工具数：%s%d%s   强制重编：%s%s%s\n' \
  "$C_DIM" "$C_RESET" "$C_BOLD" "$total" "$C_RESET" \
  "$C_BOLD" "$([ "$FORCE" = "1" ] && echo 是 || echo 否)" "$C_RESET"
echo ""

for row in "${BUILD_ROWS[@]}"; do
  IFS=$'\t' read -r source_name id version type entry subpath <<< "$row"
  cur=$((cur + 1))

  prefix=$(progress_prefix "building" "$cur" "$total" "$id" "$type")
  entry_path="$DK_ROOT/modules/$id/$entry"

  need_compile=0
  if [ "$FORCE" = "1" ]; then
    need_compile=1
  elif [ ! -f "$INDEX" ]; then
    need_compile=1
  elif [ "${IDX_VER[$id]:-}" != "$version" ]; then
    need_compile=1
  elif [ ! -f "$entry_path" ]; then
    need_compile=1
  fi

  if [ "$need_compile" = "0" ]; then
    skipped=$((skipped + 1))
    progress_status_skip "$prefix"
    continue
  fi

  work_dir="$DK_ROOT/source-code/$source_name"
  [ -n "$subpath" ] && work_dir="$work_dir/$subpath"

  out_dir="$DK_ROOT/modules/$id"
  mkdir -p "$out_dir"
  out="$out_dir/$entry"

  log=$(mktemp)
  SECONDS=0

  # 流式条件：-v 或（rust 且 TTY）
  should_stream=0
  [ "$VERBOSE" = "1" ] && should_stream=1
  if [ "$type" = "rust" ] && [ -t 1 ]; then
    should_stream=1
  fi

  rc=0
  if [ "$should_stream" = "1" ]; then
    progress_inline "$prefix" "compiling…"
    printf '\n'
    case "$type" in
      rust)
        (cd "$work_dir" && cargo build --release 2>&1) | tee "$log" | sed 's/^/      /' || rc=${PIPESTATUS[0]}
        if [ "$rc" = "0" ]; then
          cp "$work_dir/target/release/$entry" "$out" || rc=$?
        fi
        ;;
      *)
        build_tool "$type" "$work_dir" "$out" "$entry" 2>&1 | tee "$log" | sed 's/^/      /' || rc=${PIPESTATUS[0]}
        ;;
    esac
    progress_clear
  else
    progress_inline "$prefix" "构建中…"
    if build_tool "$type" "$work_dir" "$out" "$entry" >"$log" 2>&1; then
      rc=0
    else
      rc=1
    fi
    progress_clear
  fi

  elapsed=$SECONDS

  if [ "$rc" = "0" ] && [ -f "$out" ]; then
    success=$((success + 1))
    progress_status_ok "$prefix" "$elapsed"
    clean_junk "$work_dir"
  else
    failed=$((failed + 1))
    progress_status_fail "$prefix" "$elapsed"
    if [ "$should_stream" = "0" ] && [ -s "$log" ]; then
      sed 's/^/      /' "$log" | tail -n 20
    fi
  fi
  rm -f "$log"
done

# ─── 5. 汇总 ───
echo ""
printf '  %s──────────────────────────────────────────────%s\n' "$C_DIM" "$C_RESET"
printf '  %s汇总%s  成功 %s%d%s   跳过 %s%d%s   失败 %s%d%s\n' \
  "$C_BOLD" "$C_RESET" \
  "$C_GREEN" "$success" "$C_RESET" \
  "$C_GRAY" "$skipped" "$C_RESET" \
  "$C_RED" "$failed" "$C_RESET"
echo ""

# ─── 6. 重建索引 ───
if [ "$success" -gt 0 ] || [ ! -f "$INDEX" ]; then
  printf '  %s重建索引 …%s\n' "$C_DIM" "$C_RESET"
  bash "$DK_ROOT/main/index.sh" || true
fi

# ─── 7. 退出码 ───
[ "$failed" -gt 0 ] && exit 1
exit 0
