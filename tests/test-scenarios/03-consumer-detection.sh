#!/usr/bin/env bash
set -euo pipefail

# Test scenario: Consumer detection

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

echo "=== Test Scenario 3: Consumer Detection ==="
echo ""

# Check for updates
echo "Checking for updates..."
"${PROJECT_ROOT}/scripts/consumer/monitor.sh"

echo ""
echo "Pulling latest version..."
"${PROJECT_ROOT}/scripts/consumer/pull-artifact.sh" --version latest

echo ""
echo "Verifying pulled content..."
latest_dir="${PROJECT_ROOT}/data/consumer/artifacts/latest"
if [[ -d "${latest_dir}" ]]; then
    json_file=$(find "${latest_dir}" -name "*.json" -type f | head -1)
    if [[ -f "${json_file}" ]]; then
        echo "Content preview:"
        python3 -m json.tool "${json_file}" | head -20
        echo "✓ Test passed: Consumer detection and pull successful"
    else
        echo "✗ Test failed: No JSON file found"
        exit 1
    fi
else
    echo "✗ Test failed: Artifact directory not found"
    exit 1
fi
