#!/usr/bin/env bash
# dk module auto：定位 source → 已存在进编辑 / 新建扫描预填（force_save=1）
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/module/trans.sh"
source "$DK_ROOT/main/module/edit.sh"
source "$DK_ROOT/main/module/_lib/定位.sh"
source "$DK_ROOT/main/module/_lib/扫描.sh"
require jq "pkg install jq"

source_name=$(resolve_source "${1:-}") || {
  echo "用法：dk module auto [source]" >&2
  exit 1
}

source_dir="$DK_ROOT/source-code/$source_name"
module_json="$source_dir/module.json"

if [ -f "$module_json" ]; then
  echo "module.json 已存在，进入编辑模式 ..." >&2
  edit_module_json "$source_name" "$module_json"
  exit $?
fi

scan_out=$(mktemp)
tmp_json=$(mktemp)
trap 'rm -f "$scan_out" "$tmp_json"' EXIT

if ! scan_source "$source_dir" "$scan_out" || [ ! -s "$scan_out" ]; then
  err "auto: 没有扫描到可构建的工具"
  echo "hint: 检查 $source_dir 内容" >&2
  exit 1
fi

scan_rows_to_json "$scan_out" > "$tmp_json"

# 新建场景 force_save=1：编辑器直接退出也保存预填内容
edit_module_json "$source_name" "$tmp_json" 1
