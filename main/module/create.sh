#!/usr/bin/env bash
# dk module create：一键创建（复制源码 → 扫描生成 module.json → 校验 → index → build）
# 非交互：不打开编辑器
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/module/_lib/扫描.sh"
source "$DK_ROOT/main/module/_lib/校验.sh"
require jq "pkg install jq"

usage() {
  echo "用法：dk module create -i <path> -name <id> [-alias <a>]"
  echo "  -i <path>    源码路径（目录或单个脚本/二进制文件）"
  echo "  -name <id>   工具 id，同时作为 source-code/<id>/ 目录名"
  echo "  -alias <a>   可选别名（多个用逗号分隔）"
}

INPUT=""
NAME=""
ALIAS=""
while [ $# -gt 0 ]; do
  case "$1" in
    -i|--input) INPUT="${2:-}"; shift 2 ;;
    -name|--name) NAME="${2:-}"; shift 2 ;;
    -alias|--alias) ALIAS="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) err "create: 未知参数 $1"; usage >&2; exit 1 ;;
  esac
done

if [ -z "$INPUT" ] || [ -z "$NAME" ]; then
  err "create: 需要 -i <path> 与 -name <id>"
  usage >&2
  exit 1
fi
if [ ! -e "$INPUT" ]; then
  err "create: 源码路径不存在: $INPUT"
  exit 1
fi
if ! [[ "$NAME" =~ ^[a-z0-9._-]+$ ]]; then
  err "create: id 非法（只允许小写字母/数字/-/_/.）: $NAME"
  exit 1
fi

source_dir="$DK_ROOT/source-code/$NAME"
if [ -e "$source_dir" ]; then
  err "create: source 已存在: $source_dir（如需编辑用 dk module edit $NAME）"
  exit 1
fi

# ─── 复制源码 ───
mkdir -p "$source_dir"
if [ -d "$INPUT" ]; then
  cp -r "$INPUT/." "$source_dir/"
else
  cp "$INPUT" "$source_dir/"
fi

rollback() {
  rm -rf "$source_dir"
}

# ─── 扫描生成预填 JSON ───
scan_out=$(mktemp)
tmp_json=$(mktemp)
trap 'rm -f "$scan_out" "$tmp_json"' EXIT

if ! scan_source "$source_dir" "$scan_out" || [ ! -s "$scan_out" ]; then
  rollback
  err "create: 没有扫描到可构建的工具（检查源码内容）"
  exit 1
fi
scan_rows_to_json "$scan_out" > "$tmp_json"

# 单工具时以 -name 为 id；-alias 加到第一个工具
tmp_json2=$(mktemp)
trap 'rm -f "$scan_out" "$tmp_json" "$tmp_json2"' EXIT
jq --arg name "$NAME" --arg alias "$ALIAS" '
  (keys) as $ks |
  (if ($ks | length) == 1 and $ks[0] != $name
   then {($name): .[$ks[0]]} else . end) |
  (keys[0]) as $first |
  if $alias != "" then
    .[$first].aliases = ((.[$first].aliases // []) + ($alias | split(",") | map(gsub("^\\s+|\\s+$"; "")) | map(select(length > 0))))
  else . end
' "$tmp_json" > "$tmp_json2"

if ! validate_module_json "$tmp_json2"; then
  rollback
  exit 1
fi

module_json="$source_dir/module.json"
cp "$tmp_json2" "$module_json"

# ─── 冲突预检（失败整体回滚）───
if ! bash "$DK_ROOT/main/index.sh" --check-only >&2; then
  rollback
  err "create: 冲突校验失败，已回滚"
  exit 1
fi

bash "$DK_ROOT/main/index.sh" >/dev/null

mapfile -t ids < <(jq -r 'keys[]' "$module_json")
echo "编译 ${#ids[@]} 个工具 ..."
if bash "$DK_ROOT/main/build/main.sh" "${ids[@]}"; then
  echo ""
  ok "create: $NAME 已就绪（dk $NAME）"
else
  echo ""
  warn "create: 编译有失败（源码已保留在 $source_dir，可 dk build $NAME 重试）"
  exit 1
fi
