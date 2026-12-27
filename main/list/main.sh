#!/usr/bin/env bash
# dk list 路由：""/all/help/未知
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/_lib/logo.sh"
source "$DK_ROOT/main/list/查找.sh"
source "$DK_ROOT/main/list/显示.sh"

usage() {
  echo "用法：dk list [all]"
  echo "  (无参数)  表格列出所有工具与编译状态"
  echo "  all       每个工具的全字段详情"
  echo "  help      显示本帮助"
}

show_logo

case "${1:-}" in
  "")
    find_tools
    if [ ${#ROWS[@]} -eq 0 ]; then
      echo "no modules registered"
      exit 0
    fi
    render_table
    ;;
  all)
    find_tools
    if [ ${#ROWS[@]} -eq 0 ]; then
      echo "no modules registered"
      exit 0
    fi
    render_all
    ;;
  help|-h|--help)
    usage
    exit 0
    ;;
  *)
    err "list: 未知参数 $1"
    echo "hint: dk list help" >&2
    usage
    exit 1
    ;;
esac
