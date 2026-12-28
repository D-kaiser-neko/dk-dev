#!/usr/bin/env bash
# 内部库：build_tool()（按 type 构建；产物统一 modules/<id>/<entry>）
# 参数：$1=type $2=work_dir $3=out $4=entry

build_tool() {
  local type="$1" work_dir="$2" out="$3" entry="$4"

  case "$type" in
    go)
      (cd "$work_dir" && go build -o "$out" .)
      ;;
    c)
      (cd "$work_dir" && gcc -o "$out" *.c)
      ;;
    rust)
      (cd "$work_dir" && cargo build --release) || return 1
      cp "$work_dir/target/release/$entry" "$out"
      ;;
    python)
      cp "$work_dir/$entry" "$out" || return 1
      [ -s "$out" ] || return 1
      if ! head -n1 "$out" | grep -q '^#!'; then
        local tmpf="$out.tmp"
        printf '#!/usr/bin/env python3\n' > "$tmpf"
        cat "$out" >> "$tmpf"
        mv "$tmpf" "$out"
      fi
      chmod +x "$out"
      ;;
    shell)
      cp "$work_dir/$entry" "$out" || return 1
      [ -s "$out" ] || return 1
      if ! head -n1 "$out" | grep -q '^#!'; then
        local tmpf="$out.tmp"
        printf '#!/usr/bin/env bash\n' > "$tmpf"
        cat "$out" >> "$tmpf"
        mv "$tmpf" "$out"
      fi
      chmod +x "$out"
      ;;
    binary)
      cp "$work_dir/$entry" "$out" || return 1
      chmod +x "$out"
      ;;
    *)
      echo "unknown type: $type" >&2
      return 1
      ;;
  esac
}
