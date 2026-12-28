#!/usr/bin/env bash
# dk update：dev 保护 → 线路选择 → 克隆/覆盖/赋权 → 重建索引
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"
source "$DK_ROOT/main/update/检测.sh"
source "$DK_ROOT/main/update/下载.sh"

check_dev
select_line "${1:-1}"
require git "pkg install git"

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

fetch_source
apply_update
set_permissions
rebuild_index

printf '下一步：运行 %sdk build%s 编译版本变动的工具\n' "$C_CYAN" "$C_RESET"
