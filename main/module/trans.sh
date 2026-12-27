#!/usr/bin/env bash
# 双模式：json_to_template / template_to_json（dk module trans 直接执行 / 被 edit/auto source）
# 模板为纯 key: value（冒号不对齐）；含 passthrough；alias 逗号拆分

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)}"
source "$DK_ROOT/main/_lib/common.sh"

# ─── JSON → 模板 ───
json_to_template() {
  local input="${1:-/dev/stdin}"
  jq -r '
    to_entries | to_entries[] |
    "\n# 工具 \(.key + 1)\n" +
    "name: \(.value.key)\n" +
    "alias: \((.value.value.aliases // []) | join(", "))\n" +
    "version: \(.value.value.version // "0.0.1")\n" +
    "type: \(.value.value.type // "")\n" +
    "entry: \(.value.value.entry // "")\n" +
    "subpath: \(.value.value.subpath // "")\n" +
    "passthrough: \(.value.value | if has("passthrough") then (.passthrough | tostring) else "true" end)\n" +
    "description: \(.value.value.description // "")"
  ' "$input"
}

# ─── 模板 → JSON ───
template_to_json() {
  local input="${1:-/dev/stdin}"
  awk '
    function esc(s) {
      gsub(/\\/, "\\\\", s)
      gsub(/"/, "\\\"", s)
      gsub(/\t/, "\\t", s)
      gsub(/\r/, "", s)
      return s
    }
    function reset() {
      name = ""; alias = ""; version = "0.0.1"
      type = ""; entry = ""; subpath = ""
      passthrough = "true"; description = ""
    }
    function emit(  i, n, arr, sep) {
      if (name == "") return
      if (!first) printf ",\n"
      first = 0
      printf "  \"%s\": {\n", esc(name)
      printf "    \"version\": \"%s\",\n", esc(version)
      printf "    \"type\": \"%s\",\n", esc(type)
      printf "    \"entry\": \"%s\"", esc(entry)
      if (subpath != "") printf ",\n    \"subpath\": \"%s\"", esc(subpath)
      if (alias != "") {
        n = split(alias, arr, ",")
        printf ",\n    \"aliases\": ["
        sep = ""
        for (i = 1; i <= n; i++) {
          gsub(/^[ \t]+|[ \t]+$/, "", arr[i])
          if (arr[i] == "") continue
          printf "%s\"%s\"", sep, esc(arr[i])
          sep = ", "
        }
        printf "]"
      } else {
        printf ",\n    \"aliases\": []"
      }
      printf ",\n    \"passthrough\": %s", (passthrough == "true" ? "true" : "false")
      if (description != "") printf ",\n    \"description\": \"%s\"", esc(description)
      printf "\n  }"
      reset()
    }
    BEGIN { first = 1; printf "{\n"; reset() }
    /^#[ \t]*(工具|tool|Tool)/ { emit(); next }
    /^#/ { next }
    /^[ \t]*$/ { next }
    {
      pos = index($0, ":")
      if (pos == 0) next
      k = substr($0, 1, pos - 1)
      v = substr($0, pos + 1)
      gsub(/^[ \t]+|[ \t]+$/, "", k)
      gsub(/^[ \t]+|[ \t]+$/, "", v)
      if (k == "name") name = v
      else if (k == "alias" || k == "aliases") alias = v
      else if (k == "version") version = v
      else if (k == "type") type = v
      else if (k == "entry") entry = v
      else if (k == "subpath") subpath = v
      else if (k == "passthrough") passthrough = v
      else if (k == "description" || k == "desc") description = v
    }
    END { emit(); printf "\n}\n" }
  ' "$input"
}

# ─── CLI 入口（直接执行时）───
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  if [ $# -lt 1 ]; then
    echo "用法：dk module trans <to-template|to-json> <file>" >&2
    exit 1
  fi
  op="$1"
  file="${2:-/dev/stdin}"
  case "$op" in
    to-template|j2t) json_to_template "$file" ;;
    to-json|t2j)     template_to_json "$file" ;;
    *)
      err "trans: 未知操作: $op"
      echo "用法：dk module trans <to-template|to-json> <file>" >&2
      exit 1
      ;;
  esac
fi
