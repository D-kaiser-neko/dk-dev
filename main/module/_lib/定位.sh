#!/usr/bin/env bash
# 内部库：resolve_source()（$1 或从 pwd 推导 source 名；校验目录存在）

resolve_source() {
  local source_name="${1:-}"
  if [ -z "$source_name" ]; then
    local pwd_abs prefix rel
    pwd_abs=$(pwd -P)
    prefix="$DK_ROOT/source-code/"
    if [[ "$pwd_abs" == "$prefix"* ]]; then
      rel="${pwd_abs#$prefix}"
      source_name="${rel%%/*}"
    fi
  fi
  if [ -z "$source_name" ]; then
    err "请在 source-code/<source>/ 下运行，或指定 source 参数"
    return 1
  fi
  if [ ! -d "$DK_ROOT/source-code/$source_name" ]; then
    err "source 目录不存在: $DK_ROOT/source-code/$source_name"
    return 1
  fi
  printf '%s\n' "$source_name"
}
