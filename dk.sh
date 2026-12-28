#!/usr/bin/env bash
# dk 唯一入口：极薄分发器（只做路径解析 / 内部前缀拒绝 / 两级分发 / exec）
set -euo pipefail

DK_ROOT="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
export DK_ROOT

# 按需赋权后 exec（只 chmod 即将执行的那一个）
dk_exec() {
  local target="$1"
  shift
  [ -x "$target" ] || chmod +x "$target" 2>/dev/null || true
  exec "$target" "$@"
}

# 1) 无参数 → logo
if [ $# -eq 0 ]; then
  dk_exec "$DK_ROOT/main/logo.sh"
fi

cmd="$1"
shift

# 2) 内部前缀拒绝
case "$cmd" in
  _*)
    echo "error: '$cmd' 是内部资源，不可直接调用" >&2
    exit 1
    ;;
esac

# 含路径分隔符的名字不允许命中内置（防目录穿越），直接走用户模块 fallback
case "$cmd" in
  */*|.|..)
    dk_exec "$DK_ROOT/main/run.sh" "$cmd" "$@"
    ;;
esac

# 3) 目录命令 + 显式子命令脚本
if [ -d "$DK_ROOT/main/$cmd" ] && [ $# -ge 1 ]; then
  sub="$1"
  case "$sub" in
    _*)
      echo "error: '$cmd $sub' 是内部资源，不可直接调用" >&2
      exit 1
      ;;
  esac
  case "$sub" in
    */*|.|..) ;;
    *)
      if [ -f "$DK_ROOT/main/$cmd/$sub.sh" ]; then
        shift
        dk_exec "$DK_ROOT/main/$cmd/$sub.sh" "$@"
      fi
      ;;
  esac
fi

# 4) 目录命令路由（无参 / 未知子命令由 main.sh 处理）
if [ -f "$DK_ROOT/main/$cmd/main.sh" ]; then
  dk_exec "$DK_ROOT/main/$cmd/main.sh" "$@"
fi

# 5) 扁平内置
if [ -f "$DK_ROOT/main/$cmd.sh" ]; then
  dk_exec "$DK_ROOT/main/$cmd.sh" "$@"
fi

# 6) 用户模块 fallback
dk_exec "$DK_ROOT/main/run.sh" "$cmd" "$@"
