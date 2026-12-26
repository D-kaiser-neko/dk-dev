#!/usr/bin/env bash
set -euo pipefail

DK_ROOT="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
export DK_ROOT

if [ $# -eq 0 ]; then
  target="$DK_ROOT/main/logo.sh"
  [ -x "$target" ] || chmod +x "$target" 2>/dev/null || true
  exec "$target"
fi

cmd="$1"
shift

case "$cmd" in
  _*)
    echo "error: '$cmd' 是内部资源，不可直接调用" >&2
    exit 1
    ;;
esac

# 1. 扁平内置
if [ -f "$DK_ROOT/main/$cmd.sh" ]; then
  target="$DK_ROOT/main/$cmd.sh"
  [ -x "$target" ] || chmod +x "$target" 2>/dev/null || true
  exec "$target" "$@"
fi

# 2. 分组内置
if [ -d "$DK_ROOT/main/$cmd" ]; then
  group_dir="$DK_ROOT/main/$cmd"

  if [ $# -ge 1 ]; then
    sub="$1"
    case "$sub" in
      _*)
        echo "error: '$cmd $sub' 是内部资源，不可直接调用" >&2
        exit 1
        ;;
    esac
    if [ -f "$group_dir/$sub.sh" ]; then
      shift
      target="$group_dir/$sub.sh"
      [ -x "$target" ] || chmod +x "$target" 2>/dev/null || true
      exec "$target" "$@"
    fi

    {
      echo "error: 未知子命令：$cmd $sub"
      echo "hint: dk $cmd help"
      echo ""
    } >&2
    if [ -f "$group_dir/help.sh" ]; then
      target="$group_dir/help.sh"
      [ -x "$target" ] || chmod +x "$target" 2>/dev/null || true
      "$target"
    fi
    exit 1
  fi

  if [ -f "$group_dir/help.sh" ]; then
    target="$group_dir/help.sh"
    [ -x "$target" ] || chmod +x "$target" 2>/dev/null || true
    exec "$target"
  fi

  echo "error: 分组 '$cmd' 缺少 help.sh" >&2
  exit 1
fi

# 3. 用户模块 fallback
target="$DK_ROOT/main/run.sh"
[ -x "$target" ] || chmod +x "$target" 2>/dev/null || true
exec "$target" "$cmd" "$@"