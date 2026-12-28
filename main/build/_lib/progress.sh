#!/usr/bin/env bash
# 内部库：进度条 API（初始私有于 build；第二个命令复用时整体提升到 main/_lib/）
# 依赖 _lib/common.sh 的颜色变量；label 由调用方传入（building/cleaning/downloading/...）
# 非 TTY 自动退化：无颜色 / 无进度条 / 无清行

_PROG_TTY=0
[ -t 1 ] && _PROG_TTY=1

# progress_bar <cur> <total> [width=16]：TTY 输出带色 [██░░]；非 TTY 空
progress_bar() {
  [ "$_PROG_TTY" = "1" ] || return 0
  local cur="$1" total="$2" width="${3:-16}" filled=0 bar="" i
  if [ "$total" -gt 0 ]; then
    filled=$((cur * width / total))
  fi
  for ((i=0; i<filled; i++)); do bar+="█"; done
  for ((i=filled; i<width; i++)); do bar+="░"; done
  printf '%s[%s]%s' "$C_CYAN" "$bar" "$C_RESET"
}

# progress_prefix <label> <cur> <total> <id> [type]
# TTY: [██░]  3/6  building  c  go（2 空格分隔）；非 TTY: [3/6] building c go
progress_prefix() {
  local label="$1" cur="$2" total="$3" id="$4" type="${5:-}"
  if [ "$_PROG_TTY" = "1" ]; then
    progress_bar "$cur" "$total"
    printf '  %s%2d/%d%s  %s%s%s  %s%s%s' \
      "$C_DIM" "$cur" "$total" "$C_RESET" \
      "$C_BOLD" "$label" "$C_RESET" \
      "$C_BOLD" "$id" "$C_RESET"
    if [ -n "$type" ]; then
      printf '  %s%s%s' "$C_MAGENTA" "$type" "$C_RESET"
    fi
  else
    printf '[%d/%d] %s %s' "$cur" "$total" "$label" "$id"
    if [ -n "$type" ]; then
      printf ' %s' "$type"
    fi
  fi
}

# progress_status_ok <prefix> <elapsed>
progress_status_ok() {
  if [ "$_PROG_TTY" = "1" ]; then
    printf '%s %s✓ ok%s %s(%ss)%s\n' "$1" "$C_GREEN" "$C_RESET" "$C_GRAY" "$2" "$C_RESET"
  else
    printf '%s OK (%ss)\n' "$1" "$2"
  fi
}

# progress_status_skip <prefix>
progress_status_skip() {
  if [ "$_PROG_TTY" = "1" ]; then
    printf '%s %s· 跳过%s\n' "$1" "$C_GRAY" "$C_RESET"
  else
    printf '%s SKIP\n' "$1"
  fi
}

# progress_status_fail <prefix> <elapsed>（不输出编译日志，日志由调用方显示）
progress_status_fail() {
  if [ "$_PROG_TTY" = "1" ]; then
    printf '%s %s✗ 失败%s %s(%ss)%s\n' "$1" "$C_RED" "$C_RESET" "$C_GRAY" "$2" "$C_RESET"
  else
    printf '%s FAIL (%ss)\n' "$1" "$2"
  fi
}

# progress_inline <prefix> [text="…"]：TTY 无换行；非 TTY 空
progress_inline() {
  [ "$_PROG_TTY" = "1" ] || return 0
  printf '%s %s%s%s' "$1" "$C_YELLOW" "${2:-…}" "$C_RESET"
}

# progress_clear：TTY 清行；非 TTY 空
progress_clear() {
  [ "$_PROG_TTY" = "1" ] || return 0
  printf '\r\033[2K'
}
