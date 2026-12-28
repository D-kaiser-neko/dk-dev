#!/usr/bin/env bash
# dk module 分组路由：""/help/list → help(0)；未知 → error+hint+help(1)
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/module/help.sh"

case "${1:-}" in
  ""|help|list)
    show_help
    exit 0
    ;;
  _*)
    err "'module $1' 是内部资源，不可直接调用"
    exit 1
    ;;
  *)
    err "未知子命令：module $1"
    echo "hint: dk module help" >&2
    show_help
    exit 1
    ;;
esac
