#!/usr/bin/env bash
# 内部函数：dev 检测 / 线路选择（前缀配置来自 update/version.json）

check_dev() {
  if [ -f "$DK_ROOT/dev" ]; then
    echo ""
    printf '%s  ⚠  你是开发者！%s\n' "$C_YELLOW$C_BOLD" "$C_RESET"
    echo ""
    printf '  %s检测到 dev 文件，已跳过远程更新%s\n' "$C_DIM" "$C_RESET"
    printf '  %s避免覆盖本地尚未推送的改动%s\n' "$C_DIM" "$C_RESET"
    echo ""
    printf '  %s如需更新请自行 git pull，或先移除 dev 文件后再运行 dk update%s\n' \
      "$C_GRAY" "$C_RESET"
    echo ""
    exit 1
  fi
}

# select_line <arg>：设置 REPO_ORIGIN / PREFIX / LINE_DESC；--help 输出线路说明
select_line() {
  local arg="${1:-1}"
  local cfg="$DK_ROOT/main/update/version.json"
  require jq "pkg install jq（读取线路配置）"

  REPO_ORIGIN=$(jq -r '.repo_origin' "$cfg")

  if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
    echo "用法：dk update [1|2|3|4]"
    echo ""
    echo "线路："
    jq -r '.lines[] | "  \(.line)  \(.desc)"' "$cfg"
    echo ""
    echo "不传参数默认线路 1。镜像失败会自动回退到 GitHub 原始地址。"
    exit 0
  fi

  local row
  row=$(jq -r --arg l "$arg" '.lines[] | select(.line == $l) | [.prefix, .desc] | @tsv' "$cfg")
  if [ -z "$row" ]; then
    err "update: 未知线路 '$arg'（可选 1/2/3/4）"
    echo "hint: dk update --help" >&2
    exit 1
  fi
  IFS=$'\t' read -r PREFIX LINE_DESC <<< "$row"
  LINE="$arg"
}
