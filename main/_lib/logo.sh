#!/usr/bin/env bash
# 内部库：show_logo()（依赖 _lib/common.sh 的颜色变量与 have，调用方先 source common）
# TTY：figlet 三色渐变；非 TTY / --no-color：单行降级；未装 figlet：降级提示

show_logo() {
  local font="slant" nocolor=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --no-color) nocolor=1 ;;
      --font) font="${2:-slant}"; shift ;;
    esac
    shift
  done

  if [ ! -t 1 ] || [ "$nocolor" = "1" ]; then
    printf 'D-kaiser-dev\n'
    return 0
  fi

  if have figlet; then
    local line n=0 c
    while IFS= read -r line; do
      case $((n % 3)) in
        0) c="$C_CYAN" ;;
        1) c="$C_SKY" ;;
        2) c="$C_BLUE" ;;
      esac
      printf '%s%s%s\n' "$c" "$line" "$C_RESET"
      n=$((n + 1))
    done < <(figlet -f "$font" -w 120 "D-kaiser-dev")
  else
    printf '%s  D-kaiser-dev%s\n' "$C_CYAN" "$C_RESET"
    printf '%s  （安装 figlet 可显示完整字符画：pkg install figlet）%s\n' \
      "$C_DIM" "$C_RESET"
  fi
}
