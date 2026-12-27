#!/usr/bin/env bash
# dk clean 路由
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/clean/清理.sh"

case "${1:-}" in
  -h|--help)
    echo "用法：dk clean [id]"
    echo "  (无参数)  清空整个 modules/（保留 modules.json 与白名单路径）"
    echo "  <id>      只删除 modules/<id>/"
    exit 0
    ;;
  "")
    clean_all
    ;;
  -*)
    err "clean: unknown option: $1"
    exit 1
    ;;
  *)
    clean_one "$1"
    ;;
esac
