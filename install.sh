#!/usr/bin/env bash
# 首次安装：赋权 → 软链 dk → 初始索引
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")"

chmod +x dk.sh
find main -type f -name '*.sh' -exec chmod +x {} +

if [ -n "${PREFIX:-}" ] && [ -d "$PREFIX/bin" ]; then
  ln -sf "$PWD/dk.sh" "$PREFIX/bin/dk"
  echo "已软链：$PREFIX/bin/dk"
else
  mkdir -p "$HOME/.local/bin"
  ln -sf "$PWD/dk.sh" "$HOME/.local/bin/dk"
  echo "已软链：$HOME/.local/bin/dk（请确保该目录在 PATH 中）"
fi

./dk.sh index

echo ""
echo "完成。试试：dk / dk list / dk build"
