#!/usr/bin/env bash
set -euo pipefail

# Test scenario: Version update

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

echo "=== Test Scenario 2: Version Update ==="
echo ""

# Publish v1.1.0
echo "Publishing v1.1.0..."
"${PROJECT_ROOT}/scripts/producer/publish.sh" --version v1.1.0 --set-latest

echo ""
echo "Verifying tags..."
"${PROJECT_ROOT}/bin/oras" repo tags localhost:5000/poc/content --plain-http

echo ""
echo "✓ Test passed: Version update successful"
