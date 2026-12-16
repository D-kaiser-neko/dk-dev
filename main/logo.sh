#!/usr/bin/env bash
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"

# ─── 颜色（仅 TTY 输出）───
if [ -t 1 ]; then
  C_RESET=$'\033[0m'
  C_BOLD=$'\033[1m'
  C_DIM=$'\033[2m'
  C_CYAN=$'\033[1;36m'
  C_SKY=$'\033[1;38;5;45m'
  C_BLUE=$'\033[1;34m'
  C_LINK=$'\033[1;38;5;39m'
  C_GRAY=$'\033[90m'
  C_YELLOW=$'\033[1;33m'
else
  C_RESET=""; C_BOLD=""; C_DIM=""; C_CYAN=""
  C_SKY=""; C_BLUE=""; C_LINK=""; C_GRAY=""; C_YELLOW=""
fi

# ─── ASCII 字符画：figlet -f slant ───
render_logo() {
  if command -v figlet >/dev/null 2>&1; then
    local line n=0
    while IFS= read -r line; do
      case $((n % 3)) in
        0) printf '%s%s%s\n' "$C_CYAN" "$line" "$C_RESET" ;;
        1) printf '%s%s%s\n' "$C_SKY"  "$line" "$C_RESET" ;;
        2) printf '%s%s%s\n' "$C_BLUE" "$line" "$C_RESET" ;;
      esac
      n=$((n + 1))
    done < <(figlet -f slant -w 120 "D-kaiser-dev")
  else
    printf '%s  D-kaiser-dev%s\n' "$C_CYAN" "$C_RESET"
    printf '%s  （安装 figlet 可显示完整字符画：pkg install figlet）%s\n' \
      "$C_DIM" "$C_RESET"
  fi
}

render_logo

echo ""
printf '  %sTermux 模块化工具调度器%s\n' "$C_DIM" "$C_RESET"
echo ""
printf '  %s仓库地址：%s%shttps://github.com/D-kaiser-neko/dk-dev%s\n' \
  "$C_GRAY" "$C_RESET" "$C_LINK" "$C_RESET"
echo ""

# ─── 用法 ───
printf '  %s用法：%s\n' "$C_BOLD$C_CYAN" "$C_RESET"

fmt() {
  printf '  %s%-24s%s %s%s%s\n' \
    "$C_BOLD" "$1" "$C_RESET" \
    "$C_DIM" "$2" "$C_RESET"
}

fmt 'dk <工具> [参数...]'      '调用工具（支持 id 或别名，参数原样透传）'
fmt 'dk list'                  '列出所有已注册工具及编译状态'
fmt 'dk index'                 '重建 modules.json（含别名与保留字冲突检查）'
fmt 'dk update'                '从 GitHub 拉取最新源码并赋权'
fmt 'dk build [-f] [id...]'    '增量编译版本变动或产物缺失的工具（-f 强制重编）'
fmt 'dk clean [id]'            '清理编译产物（省略 id 则清空整个 modules/）'
fmt 'dk logo'                  '显示本帮助信息'

echo ""
printf '  %s文档：%s%s%s/docs/AI初始化提示.md%s\n' \
  "$C_GRAY" "$C_RESET" "$C_LINK" "$DK_ROOT" "$C_RESET"

# ─── 开发者提示 ───
if [ -f "$DK_ROOT/dev" ]; then
  echo ""
  printf '  %s⚠ 当前为开发者模式（检测到 dev 文件），dk update 将跳过远程更新%s\n' \
    "$C_YELLOW" "$C_RESET"
fi