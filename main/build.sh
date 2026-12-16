#!/usr/bin/env bash
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"

if [ $# -lt 1 ]; then
  echo "usage: dk build <id>" >&2
  echo "note: forces recompile regardless of version match" >&2
  exit 1
fi

export FORCE=1
exec "$DK_ROOT/main/update.sh" "$@"