#!/usr/bin/env bash
set -euo pipefail

# generate_all_diagrams.sh - Generate all architecture diagrams

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Color output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $*"
}

log_step() {
    echo ""
    echo -e "${BLUE}===${NC} $* ${BLUE}===${NC}"
    echo ""
}

# Check if pipenv is available
if ! command -v pipenv &> /dev/null; then
    echo "Error: pipenv not found. Please install: pip install pipenv"
    exit 1
fi

# Check if graphviz is installed
if ! command -v dot &> /dev/null; then
    echo "Error: Graphviz not found. Please install: brew install graphviz"
    exit 1
fi

cd "${PROJECT_ROOT}"

log_step "Generating All Architecture Diagrams"

# Generate architecture overview
log_info "1/3 Generating architecture overview..."
pipenv run python docs/generate_architecture_diagram.py

# Generate workflow sequence
log_info "2/3 Generating workflow sequence..."
pipenv run python docs/generate_detailed_workflow.py

# Generate data flow
log_info "3/3 Generating data flow diagram..."
pipenv run python docs/generate_dataflow_diagram.py

log_step "Summary"

echo "Generated diagrams:"
ls -lh "${SCRIPT_DIR}"/*.png | awk '{printf "  - %-30s %8s\n", $9, $5}'

echo ""
log_info "✓ All diagrams generated successfully!"
echo ""
log_info "View diagrams:"
log_info "  docs/oras_architecture.png  - Architecture overview"
log_info "  docs/oras_workflow.png      - Workflow sequence"
log_info "  docs/oras_dataflow.png      - Data flow & state"
echo ""
log_info "Documentation:"
log_info "  docs/README.md              - Diagram descriptions"
