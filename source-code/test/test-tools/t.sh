#!/usr/bin/env bash
set -euo pipefail

# 颜色
G=$'\033[1;32m'
R=$'\033[1;31m'
C=$'\033[1;36m'
D=$'\033[2m'
B=$'\033[1m'
RST=$'\033[0m'

step() { printf "\n${C}▶${RST} ${B}%s${RST}\n" "$*"; }
ok()   { printf "  ${G}✓${RST} %s\n" "$*"; }
fail() { printf "  ${R}✗${RST} %s\n" "$*"; }
info() { printf "  ${D}· %s${RST}\n" "$*"; }

PASS=0
FAIL=0

# ─── 0. 进入测试目录 ───
step "0/8 进入 source-code/test"
cd ~/dk-dev/source-code/test
ok "$(pwd)"

# ─── 1. 清理旧 module.json ───
step "1/8 删除旧 module.json"
if [ -f module.json ]; then
  rm -f module.json
  ok "已删除"
else
  info "不存在，跳过"
fi

# ─── 2. auto 重新扫描（跳过编辑器）───
step "2/8 重新扫描 module.json（EDITOR=true 跳过编辑器）"
if EDITOR=true dk module auto; then
  ok "module.json 已生成并编译"
else
  fail "auto 失败"
  exit 1
fi

# ─── 3-8. 逐个测试工具 ───
step "3/8 测试 dk c"
if out=$(dk c 2>&1); then ok "$out"; PASS=$((PASS+1)); else fail "$out"; FAIL=$((FAIL+1)); fi

step "4/8 测试 dk python"
if out=$(dk python 2>&1); then ok "$out"; PASS=$((PASS+1)); else fail "$out"; FAIL=$((FAIL+1)); fi

step "5/8 测试 dk rust"
if out=$(dk rust 2>&1); then ok "$out"; PASS=$((PASS+1)); else fail "$out"; FAIL=$((FAIL+1)); fi

step "6/8 测试 dk shell"
if out=$(dk shell 2>&1); then ok "$out"; PASS=$((PASS+1)); else fail "$out"; FAIL=$((FAIL+1)); fi

step "7/8 测试 dk go"
if out=$(dk go 2>&1); then ok "$out"; PASS=$((PASS+1)); else fail "$out"; FAIL=$((FAIL+1)); fi

# ─── 8. 返回 dk-dev ───
step "8/8 返回 dk-dev"
cd ~/dk-dev
ok "$(pwd)"

# ─── 汇总 ───
echo ""
printf "${C}═══════════════════════════════════════${RST}\n"
printf "${B}汇总${RST}：${G}成功 %d${RST} / ${R}失败 %d${RST}\n" "$PASS" "$FAIL"
printf "${C}═══════════════════════════════════════${RST}\n"

[ "$FAIL" -eq 0 ]