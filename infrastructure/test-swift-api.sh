#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
grep -qx 'EMAIL_PROVIDER=local' backend/.env
grep -qx 'NODE_ENV=development' backend/.env
mkdir -p .local
swiftc -D DEBUG -swift-version 6 -parse-as-library apps/ios/LIVORA/Core/{Network,Entry,Repository}.swift \
  apps/ios/LIVORA/Finance/{Ledger,FinancialAnalysis}.swift infrastructure/LocalCheck.swift -o .local/swift-api
if [[ "${1:-}" == "--bridge" ]]; then
    export LIVORA_LAB="$(cat .local/bridge.json)"
fi
.local/swift-api
