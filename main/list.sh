#!/usr/bin/env bash
#usage: dk list
#desc: 列出所有已注册工具及编译状态
#order: 10
#version: 0.1.0
set -euo pipefail

if ! command -v jq >/dev/null 2>&1; then
  echo "error: jq is required. install: pkg install jq" >&2
  exit 1
fi

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"
INDEX="$DK_ROOT/modules.json"

if [ ! -f "$INDEX" ]; then
  echo "no index found, run 'dk index' to generate" >&2
  exit 1
fi

count=$(jq '.tools | length' "$INDEX")
if [ "$count" = "0" ]; then
  echo "no modules registered"
  exit 0
fi

if [ -t 1 ]; then
  C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'
  C_CYAN=$'\033[36m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
  C_BLUE=$'\033[34m'; C_MAGENTA=$'\033[35m'
else
  C_RESET=""; C_BOLD=""; C_DIM=""; C_CYAN=""
  C_GREEN=""; C_YELLOW=""; C_BLUE=""; C_MAGENTA=""
fi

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

pad() {
  local s="$1" target="$2" cur pad_n
  cur=$(dwidth "$s")
  pad_n=$((target - cur))
  [ $pad_n -lt 0 ] && pad_n=0
  printf '%s%*s' "$s" $pad_n ''
}

trunc() {
  local s="$1" max="$2" cur
  cur=$(dwidth "$s")
  if [ "$cur" -le "$max" ]; then
    printf '%s' "$s"
  else
    # 按字符截断并加 …
    local out="" w=0 c i
    for ((i=0; i<${#s}; i++)); do
      c="${s:i:1}"
      local cw
      cw=$(dwidth "$c")
      if [ $((w + cw)) -gt $((max - 1)) ]; then
        break
      fi
      out+="$c"
      w=$((w + cw))
    done
    printf '%s…' "$out"
  fi
}

# 终端宽度自适应
TERM_COLS="${COLUMNS:-$(tput cols 2>/dev/null || echo 80)}"

COL_SRC=20
COL_ID=12
COL_VER=7
COL_TYPE=6
COL_STATUS=11
FIXED=$((COL_SRC + COL_ID + COL_VER + COL_TYPE + COL_STATUS + 6)) # 含空格
DESC_MAX=$((TERM_COLS - FIXED))
[ "$DESC_MAX" -lt 10 ] && DESC_MAX=10

printf '%s%s %s %s %s %s %s%s\n' \
  "$C_BOLD$C_CYAN" \
  "$(pad 'SOURCE' $COL_SRC)" \
  "$(pad 'ID' $COL_ID)" \
  "$(pad 'VER' $COL_VER)" \
  "$(pad 'TYPE' $COL_TYPE)" \
  "$(pad 'STATUS' $COL_STATUS)" \
  "DESCRIPTION" \
  "$C_RESET"

printf '%s%s%s\n' "$C_DIM" "$(printf '─%.0s' $(seq 1 "$TERM_COLS"))" "$C_RESET"

jq -r '
  .tools | to_entries | sort_by(.value.source, .key) | .[] |
  "\(.value.source)\t\(.key)\t\(.value.version)\t\(.value.type)\t\(.value.path)\t\(.value.description // "")"
' "$INDEX" | while IFS=$'\t' read -r source id version type path desc; do
  if [ -f "$DK_ROOT/$path" ]; then
    status="ready"; status_color="$C_GREEN"
  else
    status="needs_build"; status_color="$C_YELLOW"
  fi

  source_s=$(trunc "$source" $COL_SRC)
  id_s=$(trunc "$id" $COL_ID)
  desc_s=$(trunc "$desc" $DESC_MAX)

  printf '%s%s%s %s%s%s %s%s%s %s%s%s %s%s%s %s%s%s\n' \
    "$C_BLUE"       "$(pad "$source_s" $COL_SRC)"   "$C_RESET" \
    "$C_BOLD"       "$(pad "$id_s" $COL_ID)"        "$C_RESET" \
    "$C_CYAN"       "$(pad "$version" $COL_VER)"    "$C_RESET" \
    "$C_MAGENTA"    "$(pad "$type" $COL_TYPE)"      "$C_RESET" \
    "$status_color" "$(pad "$status" $COL_STATUS)"  "$C_RESET" \
    "$C_DIM"        "$desc_s"                       "$C_RESET"
done