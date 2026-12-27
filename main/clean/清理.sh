#!/usr/bin/env bash
# 内部函数：clean_all() / clean_one()
# 白名单：main/clean/白名单.json（modules/ 下受保护的相对路径数组，当前为空）

_clean_whitelist() {
  local wl="$DK_ROOT/main/clean/白名单.json"
  if [ -f "$wl" ] && have jq; then
    jq -r 'if type == "array" then .[] else empty end' "$wl" 2>/dev/null
  fi
}

clean_all() {
  if [ ! -d "$DK_ROOT/modules" ]; then
    info "nothing to clean (modules/ not found)"
    return 0
  fi
  local protected=() p entry name kept=0
  mapfile -t protected < <(_clean_whitelist)
  if [ ${#protected[@]} -eq 0 ]; then
    rm -rf "$DK_ROOT/modules"
    ok "cleaned: modules/"
    return 0
  fi
  shopt -s nullglob
  for entry in "$DK_ROOT/modules"/*; do
    name="${entry##*/}"
    local skip=0
    for p in "${protected[@]}"; do
      [ "$name" = "$p" ] && { skip=1; break; }
    done
    if [ "$skip" = "1" ]; then
      kept=$((kept + 1))
    else
      rm -rf "$entry"
    fi
  done
  shopt -u nullglob
  ok "cleaned: modules/（保留白名单 $kept 项）"
}

clean_one() {
  local id="$1"
  local dir="$DK_ROOT/modules/$id"
  if [ ! -d "$dir" ]; then
    err "clean: not found: modules/$id"
    exit 1
  fi
  rm -rf "$dir"
  ok "cleaned: modules/$id"
}
