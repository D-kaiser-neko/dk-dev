#!/usr/bin/env bash
set -euo pipefail

DK_ROOT="${DK_ROOT:-$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)}"

cat <<'EOF'
  ____   _  __        _                 ____              
 |  _ \ | |/ /       (_)               |  _ \  _____   __ 
 | | | || ' /  __ _   _  ___  ___  _ __| | | |/ _ \ \ / / 
 | |_| || . \ / _` | | |/ __|/ _ \| '__| |_| |  __/\ V /  
 |____/ |_|\_\\__,_| |_|\___|\___/|_|  |____/ \___| \_/   
                                                          
  Modular toolkit dispatcher for Termux
EOF

echo ""
echo "Usage:"
echo "  dk <name> [args...]      Invoke a tool (by id or alias)"
echo "  dk list                  List registered tools"
echo "  dk index                 Rebuild modules.json (with conflict check)"
echo "  dk update [id]           Build tools whose version changed"
echo "  dk build <id>            Force rebuild a specific tool"
echo "  dk clean [id]            Remove build artifacts"
echo "  dk logo                  Show this help"
echo ""
echo "Docs: $DK_ROOT/docs/AI初始化提示.md"