#!/usr/bin/env bash
# 双模式：edit_module_json()（dk module edit 直接执行 / 被 auto source）
# 流程：模板编辑 → 解析校验 → 写入 → 冲突预检（失败回滚）→ index → build

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/module/trans.sh"
source "$DK_ROOT/main/module/_lib/校验.sh"

# edit_module_json <source> <init_json> [force_save]
# force_save=1：无改动也保存（auto 新建场景）；默认 0：无改动退出不保存
edit_module_json() {
  local source_name="$1"
  local init_json="$2"
  local force_save="${3:-0}"
  local source_dir="$DK_ROOT/source-code/$source_name"
  local module_json="$source_dir/module.json"

  local EDITOR_BIN="${VISUAL:-${EDITOR:-}}"
  if [ -z "$EDITOR_BIN" ]; then
    local c
    for c in nano vim vi; do
      if have "$c"; then EDITOR_BIN="$c"; break; fi
    done
  fi
  if [ -z "$EDITOR_BIN" ]; then
    err "未找到编辑器，请设置 \$EDITOR"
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

  if [ "$force_save" != "1" ] && cmp -s "$tmp_tpl_orig" "$tmp_tpl"; then
    echo "无改动，退出"
    return 0
  fi

  template_to_json "$tmp_tpl" > "$tmp_json"

  if ! validate_module_json "$tmp_json"; then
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

  if ! bash "$DK_ROOT/main/index.sh" --check-only >/dev/null 2>&1; then
    echo "" >&2
    bash "$DK_ROOT/main/index.sh" --check-only >&2 || true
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

  bash "$DK_ROOT/main/index.sh" >/dev/null 2>&1 || true

  local ids
  mapfile -t ids < <(jq -r 'keys[]' "$tmp_json")
  if [ ${#ids[@]} -gt 0 ]; then
    echo "编译 ${#ids[@]} 个工具 ..."
    if bash "$DK_ROOT/main/build/main.sh" "${ids[@]}"; then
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

# ─── CLI 入口（dk module edit 直接调用时）───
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
    err "source 目录不存在: $source_dir"
    exit 1
  fi
  if [ ! -f "$module_json" ]; then
    err "$module_json 不存在"
    echo "hint: dk module auto $source_name" >&2
    exit 1
  fi

  edit_module_json "$source_name" "$module_json"
fi
