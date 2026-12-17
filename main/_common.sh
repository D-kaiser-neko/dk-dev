#!/usr/bin/env bash
# 内部公共函数库（下划线开头，不参与分发/logo/保留字）

# 颜色（仅 TTY 输出）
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
  C_GREEN=$'\033[1;32m'
  C_MAGENTA=$'\033[35m'
  C_RED=$'\033[31m'
else
  C_RESET=""; C_BOLD=""; C_DIM=""; C_CYAN=""
  C_SKY=""; C_BLUE=""; C_LINK=""; C_GRAY=""
  C_YELLOW=""; C_GREEN=""; C_MAGENTA=""; C_RED=""
fi

# 显示宽度（中文/全角算 2）
dwidth() {
  local s="$1" w=0 n i c cp
  n=${#s}
  for ((i=0; i<n; i++)); do
    c="${s:i:1}"
    cp=$(printf '%d' "'$c" 2>/dev/null) || cp=32
    if { [ "$cp" -ge 44032 ] && [ "$cp" -le 55203 ]; } || \
       { [ "$cp" -ge 11904 ] && [ "$cp" -le 42191 ]; } || \
       { [ "$cp" -ge 63744 ] && [ "$cp" -le 64255 ]; } || \
       { [ "$cp" -ge 65280 ] && [ "$cp" -le 65519 ]; } || \
       { [ "$cp" -ge 12352 ] && [ "$cp" -le 12447 ]; }; then
      w=$((w+2))
    else
      w=$((w+1))
    fi
  done
  echo "$w"
}

# 按显示宽度右侧补空格
pad() {
  local s="$1" target="$2"
  if [[ "$s" =~ ^[!-~]+$ ]]; then
    printf '%-*s' "$target" "$s"
    return
  fi
  local cur pad_n
  cur=$(dwidth "$s")
  pad_n=$((target - cur))
  [ $pad_n -lt 0 ] && pad_n=0
  printf '%s%*s' "$s" $pad_n ''
}

# 按显示宽度截断并加 …
trunc() {
  local s="$1" max="$2" cur
  cur=$(dwidth "$s")
  if [ "$cur" -le "$max" ]; then
    printf '%s' "$s"
    return
  fi
  local out="" w=0 c i cw
  for ((i=0; i<${#s}; i++)); do
    c="${s:i:1}"
    cw=$(dwidth "$c")
    if [ $((w + cw)) -gt $((max - 1)) ]; then
      break
    fi
    out+="$c"
    w=$((w + cw))
  done
  printf '%s…' "$out"
}
