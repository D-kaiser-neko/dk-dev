#!/usr/bin/env bash
#usage: dk module edit <source>
#desc: 编辑 source-code/<source>/module.json
#order: 36
#version: 0.1.0
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/module/trans.sh"

# ─── 核心编辑流程（被 auto.sh 复用）───
# 参数：$1 = source_name，$2 = 初始 JSON 文件路径
# 函数定义改为接收第三个参数 force_save（默认 0）
edit_module_json() {
  local source_name="$1"
  local init_json="$2"
  local force_save="${3:-0}"
  local source_dir="$DK_ROOT/source-code/$source_name"
  local module_json="$source_dir/module.json"

  # 选择编辑器（不变）
  local EDITOR_BIN="${VISUAL:-${EDITOR:-}}"
  if [ -z "$EDITOR_BIN" ]; then
    local c
    for c in nano vim vi; do
      if command -v "$c" >/dev/null 2>&1; then
        EDITOR_BIN="$c"; break
      fi
    done
  fi
  if [ -z "$EDITOR_BIN" ]; then
    echo "error: 未找到编辑器，请设置 \$EDITOR" >&2
    return 1
  fi

  local tmp_tpl tmp_tpl_orig tmp_json
  tmp_tpl=$(mktemp)
  tmp_tpl_orig=$(mktemp)
  tmp_json=$(mktemp)
  trap 'rm -f "$tmp_tpl" "$tmp_tpl_orig" "$tmp_json"' RETURN

  json_to_template "$init_json" > "$tmp_tpl"
  cp "$tmp_tpl" "$tmp_tpl_orig"

  "$EDITOR_BIN" "$tmp_tpl"

  # ★ 关键改动：force_save=1 时跳过 cmp 检查
  if [ "$force_save" != "1" ] && cmp -s "$tmp_tpl_orig" "$tmp_tpl"; then
    echo "无改动，退出"
    return 0
  fi

  template_to_json "$tmp_tpl" > "$tmp_json"

  # 校验
  if ! jq -e 'length > 0' "$tmp_json" >/dev/null 2>&1; then
    echo "error: 模板解析为空" >&2
    return 1
  fi

  local missing
  missing=$(jq -r 'to_entries[] | select((.value.version // "") == "" or (.value.type // "") == "" or (.value.entry // "") == "") | .key' "$tmp_json")
  if [ -n "$missing" ]; then
    echo "error: 以下工具缺少必填字段（version / type / entry）：" >&2
    echo "$missing" | sed 's/^/  - /' >&2
    return 1
  fi

  local bad_type
  bad_type=$(jq -r 'to_entries[] | select(.value.type | IN("go","c","rust","python","shell","binary") | not) | "  - \(.key): \(.value.type)"' "$tmp_json")
  if [ -n "$bad_type" ]; then
    echo "error: type 非法（只能是 go / c / rust / python / shell / binary）：" >&2
    echo "$bad_type" >&2
    return 1
  fi

  # 写入（先备份用于冲突恢复）
  mkdir -p "$source_dir"
  local backup=""
  if [ -f "$module_json" ]; then
    backup=$(mktemp)
    cp "$module_json" "$backup"
  fi
  cp "$tmp_json" "$module_json"

  # 冲突校验
  if ! "$DK_ROOT/main/index.sh" --check-only >/dev/null 2>&1; then
    echo "" >&2
    "$DK_ROOT/main/index.sh" --check-only >&2 || true
    if [ -n "$backup" ]; then
      cp "$backup" "$module_json"
      echo "已恢复原始 module.json" >&2
      rm -f "$backup"
    else
      rm -f "$module_json"
      echo "已删除新建的 module.json" >&2
    fi
    return 1
  fi
  [ -n "$backup" ] && rm -f "$backup"

  echo ""
  echo "已写入 $module_json"
  echo ""

  # 重建索引（保证 alias / description 最新）
  "$DK_ROOT/main/index.sh" >/dev/null 2>&1 || true

  # 自动 build 该 source 下的所有工具
  local ids
  mapfile -t ids < <(jq -r 'keys[]' "$tmp_json")
  if [ ${#ids[@]} -gt 0 ]; then
    echo "编译 ${#ids[@]} 个工具 ..."
    if "$DK_ROOT/main/build.sh" "${ids[@]}"; then
      echo ""
      printf '%s完成%s\n' "$C_GREEN" "$C_RESET"
    else
      echo ""
      printf '%s编译有失败%s\n' "$C_YELLOW" "$C_RESET"
      return 1
    fi
  fi
  return 0
}

# ─── CLI 入口（被 dk module edit 直接调用时）───
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  if [ $# -lt 1 ]; then
    echo "用法：dk module edit <source>" >&2
    echo "  <source> = source-code/ 下的目录名" >&2
    echo "  注意：编辑的是整个 module.json，会同时包含该 source 下的所有工具" >&2
    exit 1
  fi

  source_name="$1"
  source_dir="$DK_ROOT/source-code/$source_name"
  module_json="$source_dir/module.json"

  if [ ! -d "$source_dir" ]; then
    echo "error: source 目录不存在: $source_dir" >&2
    exit 1
  fi

  if [ ! -f "$module_json" ]; then
    echo "error: $module_json 不存在" >&2
    echo "hint: dk module auto $source_name" >&2
    exit 1
  fi

  edit_module_json "$source_name" "$module_json"
fi