#!/usr/bin/env bash
# 内部函数：render_table() / render_all()（展示层，消费 ROWS）

render_table() {
  local TERM_COLS COL_SRC=20 COL_ID=12 COL_VER=7 COL_TYPE=6 COL_STATUS=11
  TERM_COLS="${COLUMNS:-$(tput cols 2>/dev/null || echo 80)}"
  local FIXED=$((COL_SRC + COL_ID + COL_VER + COL_TYPE + COL_STATUS + 6))
  local DESC_MAX=$((TERM_COLS - FIXED))
  [ "$DESC_MAX" -lt 10 ] && DESC_MAX=10

  local h_src h_id h_ver h_type h_status
  pad_to h_src    'SOURCE' $COL_SRC
  pad_to h_id     'ID'     $COL_ID
  pad_to h_ver    'VER'    $COL_VER
  pad_to h_type   'TYPE'   $COL_TYPE
  pad_to h_status 'STATUS' $COL_STATUS

  printf '%s%s %s %s %s %s %s%s\n' \
    "$C_BOLD$C_CYAN" "$h_src" "$h_id" "$h_ver" "$h_type" "$h_status" \
    "DESCRIPTION" "$C_RESET"

  local sep="" i
  for ((i=0; i<TERM_COLS; i++)); do sep+="─"; done
  printf '%s%s%s\n' "$C_DIM" "$sep" "$C_RESET"

  local row source id version type path desc aliases
  local status status_color source_s id_s desc_s
  local source_p id_p ver_p type_p status_p
  for row in "${ROWS[@]}"; do
    IFS=$'\x1f' read -r source id version type path desc aliases <<< "$row"

    if [ -f "$DK_ROOT/$path" ]; then
      status="ready"; status_color="$C_GREEN"
    else
      status="needs_build"; status_color="$C_YELLOW"
    fi

    trunc_to source_s "$source" $COL_SRC
    trunc_to id_s     "$id"     $COL_ID
    trunc_to desc_s   "$desc"   $DESC_MAX

    pad_to source_p "$source_s" $COL_SRC
    pad_to id_p     "$id_s"     $COL_ID
    pad_to ver_p    "$version"  $COL_VER
    pad_to type_p   "$type"     $COL_TYPE
    pad_to status_p "$status"   $COL_STATUS

    printf '%s%s%s %s%s%s %s%s%s %s%s%s %s%s%s %s%s%s\n' \
      "$C_BLUE"       "$source_p" "$C_RESET" \
      "$C_BOLD"       "$id_p"     "$C_RESET" \
      "$C_CYAN"       "$ver_p"    "$C_RESET" \
      "$C_MAGENTA"    "$type_p"   "$C_RESET" \
      "$status_color" "$status_p" "$C_RESET" \
      "$C_DIM"        "$desc_s"   "$C_RESET"
  done
}

render_all() {
  local row source id version type path desc aliases full
  local size mtime perms status kp
  for row in "${ROWS[@]}"; do
    IFS=$'\x1f' read -r source id version type path desc aliases <<< "$row"
    full="$DK_ROOT/$path"
    if [ -f "$full" ]; then
      size=$(du -h "$full" 2>/dev/null | awk '{print $1}')
      mtime=$(date -r "$full" '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo "?")
      if [ -x "$full" ]; then perms="可执行"; else perms="不可执行"; fi
      status="${C_GREEN}ready${C_RESET}"
    else
      size="—"; mtime="—"; perms="—"
      status="${C_YELLOW}needs_build${C_RESET}"
    fi

    echo ""
    _emit() {
      pad_to kp "$1" 12
      printf '  %s%s%s %s\n' "$C_DIM" "$kp" "$C_RESET" "$2"
    }
    _emit "ID"       "${C_BOLD}$id${C_RESET}"
    _emit "描述"     "${desc:-—}"
    _emit "版本"     "$version"
    _emit "类型"     "$type"
    _emit "别名"     "${aliases:-—}"
    _emit "来源"     "$source"
    _emit "产物"     "$path"
    _emit "大小"     "$size"
    _emit "修改时间" "$mtime"
    _emit "权限"     "$perms"
    _emit "状态"     "$status"
  done
  echo ""
}
