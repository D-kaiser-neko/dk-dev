#!/usr/bin/env bash
#usage: dk build [-f] [-v] [id...]
#desc: 增量编译版本变动或产物缺失的工具（-f 强制重编，-v 显示编译输出）
#order: 40
#version: 0.1.2
set -euo pipefail

if ! command -v jq >/dev/null 2>&1; then
  echo "error: jq is required. install: pkg install jq" >&2
  exit 1
fi

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"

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
    -*) echo "unknown option: $arg" >&2; exit 1 ;;
    *) TARGETS+=("$arg") ;;
  esac
done

build_tool() {
  local type="$1" work_dir="$2" out="$3" entry="$4"

  case "$type" in
    go)
      (cd "$work_dir" && go build -o "$out" .)
      ;;
    c)
      (cd "$work_dir" && gcc -o "$out" *.c)
      ;;
    rust)
      (cd "$work_dir" && cargo build --release) || return 1
      cp "$work_dir/target/release/$entry" "$out"
      ;;
    python)
      cp "$work_dir/$entry" "$out" || return 1
      [ -s "$out" ] || return 1
      if ! head -n1 "$out" | grep -q '^#!'; then
        local tmpf="$out.tmp"
        printf '#!/usr/bin/env python3\n' > "$tmpf"
        cat "$out" >> "$tmpf"
        mv "$tmpf" "$out"
      fi
      chmod +x "$out"
      ;;
    shell)
      cp "$work_dir/$entry" "$out" || return 1
      [ -s "$out" ] || return 1
      if ! head -n1 "$out" | grep -q '^#!'; then
        local tmpf="$out.tmp"
        printf '#!/usr/bin/env bash\n' > "$tmpf"
        cat "$out" >> "$tmpf"
        mv "$tmpf" "$out"
      fi
      chmod +x "$out"
      ;;
    binary)
      cp "$work_dir/$entry" "$out" || return 1
      chmod +x "$out"
      ;;
    *)
      echo "unknown type: $type" >&2
      return 1
      ;;
  esac
}

clean_junk() {
  local dir="$1"
  rm -rf "$dir/target" "$dir/build" "$dir/__pycache__"
  find "$dir" -maxdepth 2 -name '*.o' -delete 2>/dev/null || true
  find "$dir" -maxdepth 2 -name '*.tmp' -delete 2>/dev/null || true
}

progress_bar() {
  local cur="$1" total="$2" width=16
  local filled=0 empty=0 bar="" i
  if [ "$total" -gt 0 ]; then
    filled=$(( cur * width / total ))
  fi
  empty=$(( width - filled ))
  for ((i=0; i<filled; i++)); do bar+="█"; done
  for ((i=0; i<empty; i++)); do bar+="░"; done
  printf '%s%s%s' "$C_CYAN" "$bar" "$C_RESET"
}

# ─────── 1. 预检 ───────

"$DK_ROOT/main/index.sh" --check-only

# ─────── 2. 收集工具列表 ───────

mkdir -p "$DK_ROOT/modules"

list_file=$(mktemp)
matched_file=$(mktemp)
trap 'rm -f "$list_file" "$matched_file"' EXIT

shopt -s nullglob
module_files=("$DK_ROOT"/source-code/*/module.json)
shopt -u nullglob

if [ ${#module_files[@]} -eq 0 ]; then
  echo "没有找到 source-code/*/module.json"
  exit 0
fi

for file in "${module_files[@]}"; do
  source_dir="${file%/module.json}"
  source_name="${source_dir##*/}"
  jq -r --arg src "$source_name" '
    to_entries[] |
    [$src, .key, (.value.version // ""), (.value.type // ""), (.value.entry // ""), (.value.subpath // "")] | @tsv
  ' "$file" >> "$list_file"
done

if [ ${#TARGETS[@]} -gt 0 ]; then
  while IFS=$'\t' read -r src id ver typ ent sub; do
    for t in "${TARGETS[@]}"; do
      if [ "$id" = "$t" ]; then
        printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$src" "$id" "$ver" "$typ" "$ent" "$sub" >> "$matched_file"
        break
      fi
    done
  done < "$list_file"

  for t in "${TARGETS[@]}"; do
    if ! cut -f2 "$matched_file" 2>/dev/null | grep -qx "$t"; then
      echo "warning: 未找到工具 id: $t" >&2
    fi
  done
else
  cp "$list_file" "$matched_file"
fi

total=$(wc -l < "$matched_file" | tr -d ' ')
if [ "$total" -eq 0 ]; then
  echo "没有匹配的工具"
  exit 1
fi

# ─────── 3. 构建循环 ───────

INDEX="$DK_ROOT/modules.json"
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

while IFS=$'\t' read -r source_name id version type entry subpath; do
  cur=$((cur + 1))

  entry_path="$DK_ROOT/modules/$id/$entry"
  bar=$(progress_bar "$cur" "$total")

  prefix=$(printf '  [%s] %s%2d/%d%s  %s%-14s%s %s%-7s%s ' \
    "$bar" "$C_DIM" "$cur" "$total" "$C_RESET" \
    "$C_BOLD" "$id" "$C_RESET" \
    "$C_MAGENTA" "$type" "$C_RESET")

  # 判断是否需要编译
  need_compile=0
  if [ "$FORCE" = "1" ]; then
    need_compile=1
  elif [ ! -f "$INDEX" ]; then
    need_compile=1
  else
    old_version=$(jq -r --arg id "$id" '.tools[$id].version // ""' "$INDEX" 2>/dev/null || echo "")
    if [ "$old_version" != "$version" ]; then
      need_compile=1
    elif [ ! -f "$entry_path" ]; then
      need_compile=1
    fi
  fi

  if [ "$need_compile" = "0" ]; then
    skipped=$((skipped + 1))
    printf '%s%s%s %s跳过%s（已是最新）\n' \
      "$prefix" "$C_GRAY" "·" "$C_GRAY" "$C_RESET"
    continue
  fi

  work_dir="$DK_ROOT/source-code/$source_name"
  if [ -n "$subpath" ]; then
    work_dir="$work_dir/$subpath"
  fi

  out_dir="$DK_ROOT/modules/$id"
  mkdir -p "$out_dir"
  out="$out_dir/$entry"

  log=$(mktemp)
  SECONDS=0

  # 决定是否实时透传编译输出
  # · -v 时全部透传
  # · 默认：rust 在 TTY 下透传（cargo 自带进度），其他静默
  should_stream=0
  [ "$VERBOSE" = "1" ] && should_stream=1
  if [ "$type" = "rust" ] && [ -t 1 ]; then
    should_stream=1
  fi

  rc=0
  if [ "$should_stream" = "1" ]; then
    # 打印"编译中…" 单独一行，下面透传原生输出
    printf '%s%s编译中…%s\n' "$prefix" "$C_YELLOW" "$C_RESET"

    case "$type" in
      rust)
        (cd "$work_dir" && cargo build --release 2>&1) | tee "$log" | sed 's/^/      /'
        rc=${PIPESTATUS[0]}
        if [ $rc -eq 0 ]; then
          cp "$work_dir/target/release/$entry" "$out" || rc=$?
        fi
        ;;
      *)
        build_tool "$type" "$work_dir" "$out" "$entry" 2>&1 | tee "$log" | sed 's/^/      /'
        rc=${PIPESTATUS[0]}
        ;;
    esac
  else
    # 静默：单行进度，完成后原地替换
    if [ -t 1 ]; then
      printf '%s%s构建中…%s' "$prefix" "$C_YELLOW" "$C_RESET"
    fi
    if build_tool "$type" "$work_dir" "$out" "$entry" >"$log" 2>&1; then
      rc=0
    else
      rc=1
    fi
    if [ -t 1 ]; then
      printf '\r\033[2K'
    fi
  fi

  elapsed=$SECONDS

  if [ $rc -eq 0 ] && [ -f "$out" ]; then
    success=$((success + 1))
    printf '%s%s✓ ok%s %s(%ds)%s\n' \
      "$prefix" "$C_GREEN" "$C_RESET" "$C_GRAY" "$elapsed" "$C_RESET"
    clean_junk "$work_dir"
  else
    failed=$((failed + 1))
    printf '%s%s✗ 失败%s %s(%ds)%s\n' \
      "$prefix" "$C_RED" "$C_RESET" "$C_GRAY" "$elapsed" "$C_RESET"
    # 静默模式下才需要打印 log（流式模式用户已经看过输出）
    if [ "$should_stream" = "0" ] && [ -s "$log" ]; then
      sed 's/^/      /' "$log" | tail -n 20
    fi
  fi
  rm -f "$log"

done < "$matched_file"

# ─────── 4. 汇总 ───────

echo ""
printf '  %s──────────────────────────────────────────────%s\n' "$C_DIM" "$C_RESET"
printf '  %s汇总%s  成功 %s%d%s   跳过 %s%d%s   失败 %s%d%s\n' \
  "$C_BOLD" "$C_RESET" \
  "$C_GREEN" "$success" "$C_RESET" \
  "$C_GRAY" "$skipped" "$C_RESET" \
  "$C_RED" "$failed" "$C_RESET"
echo ""

# ─────── 5. 重建索引 ───────

if [ "$success" -gt 0 ] || [ ! -f "$INDEX" ]; then
  printf '  %s重建索引 …%s\n' "$C_DIM" "$C_RESET"
  "$DK_ROOT/main/index.sh" || true
fi

# ─────── 6. 退出码 ───────

if [ "$failed" -gt 0 ]; then
  exit 1
fi
exit 0