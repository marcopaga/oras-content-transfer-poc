#!/usr/bin/env bash
set -euo pipefail

# Test scenario: Initial publish

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

echo "=== Test Scenario 1: Initial Publish ==="
echo ""

# Publish v1.0.0
echo "Publishing v1.0.0..."
"${PROJECT_ROOT}/scripts/producer/publish.sh" --version v1.0.0 --set-latest

echo ""
echo "Verifying tags..."
"${PROJECT_ROOT}/bin/oras" repo tags localhost:5000/poc/content --plain-http

echo ""
echo "✓ Test passed: Initial publish successful"
