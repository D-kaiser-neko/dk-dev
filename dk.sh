#!/usr/bin/env bash
set -euo pipefail

# 解析真实路径（支持 symlink 调用）
DK_ROOT="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
export DK_ROOT

if [ $# -eq 0 ]; then
  target="$DK_ROOT/main/logo.sh"
  [ -x "$target" ] || chmod +x "$target" 2>/dev/null || true
  exec "$target"
fi

cmd="$1"
shift

# 内建子命令优先
if [ -f "$DK_ROOT/main/$cmd.sh" ]; then
  target="$DK_ROOT/main/$cmd.sh"
  [ -x "$target" ] || chmod +x "$target" 2>/dev/null || true
  exec "$target" "$@"
fi

# 用户模块 fallback
target="$DK_ROOT/main/run.sh"
[ -x "$target" ] || chmod +x "$target" 2>/dev/null || true
exec "$target" "$cmd" "$@"