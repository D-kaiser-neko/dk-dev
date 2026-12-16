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
else
  C_RESET=""; C_BOLD=""; C_DIM=""; C_CYAN=""
  C_SKY=""; C_BLUE=""; C_LINK=""; C_GRAY=""
fi

# ─── ASCII logo: figlet -f slant ───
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
    printf '%s  (install figlet for ASCII art: pkg install figlet)%s\n' "$C_DIM" "$C_RESET"
  fi
}

render_logo

echo ""
printf '  %sModular toolkit dispatcher for Termux%s\n' "$C_DIM" "$C_RESET"
echo ""
printf '  %sgithub:%s %shttps://github.com/D-kaiser-neko/dk-dev%s\n' \
  "$C_GRAY" "$C_RESET" "$C_LINK" "$C_RESET"
echo ""

# ─── Usage ───
printf '  %sUsage:%s\n' "$C_BOLD$C_CYAN" "$C_RESET"

fmt() {
  printf '  %s%-22s%s %s%s%s\n' \
    "$C_BOLD" "$1" "$C_RESET" \
    "$C_DIM" "$2" "$C_RESET"
}

fmt 'dk <name> [args...]' 'Invoke a tool (by id or alias)'
fmt 'dk list'             'List registered tools'
fmt 'dk index'            'Rebuild modules.json (with conflict check)'
fmt 'dk update [id]'      'Build tools whose version changed'
fmt 'dk build <id>'       'Force rebuild a specific tool'
fmt 'dk clean [id]'       'Remove build artifacts'
fmt 'dk logo'             'Show this help'

echo ""
printf '  %sDocs:%s %s%s/docs/AI初始化提示.md%s\n' \
  "$C_GRAY" "$C_RESET" "$C_LINK" "$DK_ROOT" "$C_RESET"