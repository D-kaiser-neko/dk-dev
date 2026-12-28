#!/usr/bin/env bash
# dk status：五节检查 + 汇总（退出码 0 全 OK / 1 有 warn / 2 有 error）
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/status/查找.sh"
source "$DK_ROOT/main/status/显示.sh"

dk_ver=$(awk 'FNR<=15 && /^#version:/ { v=substr($0,10); sub(/^[ \t]+/,"",v); sub(/[ \t\r]+$/,"",v); print v; exit }' "$DK_ROOT/main/logo.sh" 2>/dev/null)
[ -z "$dk_ver" ] && dk_ver="unknown"

printf '\n  %sdk status%s  —  v%s\n' "$C_BOLD$C_CYAN" "$C_RESET" "$dk_ver"

check_env;        render_section
check_index;      render_section
check_conflicts;  render_section
check_repo;       render_section
check_disk;       render_section

render_summary

if [ "$n_err" -gt 0 ]; then
  exit 2
elif [ "$n_warn" -gt 0 ]; then
  exit 1
fi
exit 0
