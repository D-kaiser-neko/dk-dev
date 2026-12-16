#!/usr/bin/env bash
set -euo pipefail

if ! command -v jq >/dev/null 2>&1; then
  echo "error: jq is required. install: pkg install jq" >&2
  exit 1
fi

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"

INDEX="$DK_ROOT/modules.json"

if [ ! -f "$INDEX" ]; then
  echo "no index found, run 'dk index' to generate" >&2
  exit 1
fi

count=$(jq '.tools | length' "$INDEX")
if [ "$count" = "0" ]; then
  echo "no modules registered"
  exit 0
fi

printf "%-28s %-14s %-9s %-7s %-12s %s\n" \
  "SOURCE" "ID" "VERSION" "TYPE" "STATUS" "DESCRIPTION"

jq -r '
  .tools | to_entries | sort_by(.value.source, .key) | .[] |
  "\(.value.source)\t\(.key)\t\(.value.version)\t\(.value.type)\t\(.value.path)\t\(.value.description // "")"
' "$INDEX" | while IFS=$'\t' read -r source id version type path desc; do
  if [ -f "$DK_ROOT/$path" ]; then
    status="ready"
  else
    status="needs_build"
  fi
  printf "%-28s %-14s %-9s %-7s %-12s %s\n" \
    "$source" "$id" "$version" "$type" "$status" "$desc"
done