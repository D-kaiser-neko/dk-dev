#!/usr/bin/env bash
# 内部函数：分节渲染 + 汇总（消费 _SEC_TITLE / _SEC_RESULTS / 计数器）

render_section() {
  echo ""
  printf '%s[%s]%s\n' "$C_BOLD$C_CYAN" "$_SEC_TITLE" "$C_RESET"
  local line level msg
  for line in "${_SEC_RESULTS[@]}"; do
    IFS=$'\t' read -r level msg <<< "$line"
    case "$level" in
      ok)     printf '  %s✓%s %s\n' "$C_GREEN"  "$C_RESET" "$msg" ;;
      warn)   printf '  %s⚠%s %s\n' "$C_YELLOW" "$C_RESET" "$msg" ;;
      err)    printf '  %s✗%s %s\n' "$C_RED"    "$C_RESET" "$msg" ;;
      detail) printf '    %s\n' "$msg" ;;
    esac
  done
}

render_summary() {
  echo ""
  local sep="" i
  for ((i=0; i<48; i++)); do sep+="═"; done
  printf '  %s%s%s\n' "$C_DIM" "$sep" "$C_RESET"
  printf '  汇总：%s%d ok%s，%s%d warn%s，%s%d error%s\n' \
    "$C_GREEN"  "$n_ok"   "$C_RESET" \
    "$C_YELLOW" "$n_warn" "$C_RESET" \
    "$C_RED"    "$n_err"  "$C_RESET"
  if [ "$n_err" -gt 0 ]; then
    printf '  建议：先修复 error 项\n'
  elif [ "$n_warn" -gt 0 ]; then
    printf '  建议：检查 warn 项\n'
  else
    printf '  %s全部正常%s\n' "$C_GREEN" "$C_RESET"
  fi
}
