#!/usr/bin/env bash
# 内部库：clean_junk()（黑名单清理构建垃圾；不碰源码/资源/产物）
# 参数：$1=work_dir

clean_junk() {
  local dir="$1"
  rm -rf "$dir/target" "$dir/build" "$dir/__pycache__"
  find "$dir" -maxdepth 2 \( -name '*.o' -o -name '*.tmp' \) -delete 2>/dev/null || true
}
