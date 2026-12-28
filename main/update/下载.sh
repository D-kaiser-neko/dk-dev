#!/usr/bin/env bash
# 内部函数：clone / archive 覆盖 / 赋权 / 重建索引
# 依赖全局：REPO_ORIGIN PREFIX LINE_DESC LINE TMP_DIR

fetch_source() {
  local mirror="${PREFIX}${REPO_ORIGIN}"
  printf '%s拉取最新源码（线路 %s：%s）：%s%s%s\n' \
    "$C_CYAN" "$LINE" "$LINE_DESC" "$C_RESET" "$mirror" "$C_RESET"

  if git clone --depth 1 --progress "$mirror" "$TMP_DIR"; then
    return 0
  fi

  printf '\n%s镜像拉取失败，回退到原始地址重试 ...%s\n' "$C_YELLOW" "$C_RESET"
  rm -rf "$TMP_DIR" && mkdir -p "$TMP_DIR"
  printf '%s拉取最新源码（原始）：%s%s%s\n' "$C_CYAN" "$C_RESET" "$REPO_ORIGIN" "$C_RESET"
  if git clone --depth 1 --progress "$REPO_ORIGIN" "$TMP_DIR"; then
    return 0
  fi

  err "update: 拉取失败（网络或仓库地址问题）"
  exit 1
}

# archive 覆盖工作树（modules/、modules.json、.git/ 不在 archive 内，天然保留）
apply_update() {
  printf '%s应用更新到 %s ...%s\n' "$C_DIM" "$DK_ROOT" "$C_RESET"
  if ! git -C "$TMP_DIR" archive HEAD | tar -x -C "$DK_ROOT"; then
    err "update: 更新应用失败"
    exit 1
  fi
}

set_permissions() {
  chmod +x "$DK_ROOT/dk.sh" 2>/dev/null || true
  if [ -d "$DK_ROOT/main" ]; then
    find "$DK_ROOT/main" -type f -name '*.sh' -exec chmod +x {} + 2>/dev/null || true
  fi
}

rebuild_index() {
  if have jq && [ -f "$DK_ROOT/main/index.sh" ]; then
    printf '%s重建索引 ...%s\n' "$C_DIM" "$C_RESET"
    if bash "$DK_ROOT/main/index.sh"; then
      echo ""
    else
      warn "索引重建失败，稍后手动运行 'dk index'"
    fi
  fi
}
