#!/usr/bin/env bash
set -euo pipefail

# publish.sh - Create and push versioned content (wrapper script)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
STAGING_DIR="${PROJECT_ROOT}/data/producer/staging"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $*"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $*"
}

log_step() {
    echo ""
    echo -e "${BLUE}===${NC} $* ${BLUE}===${NC}"
}

usage() {
    echo "Usage: $0 --version <semver> [--set-latest] [--template <path>]"
    echo ""
    echo "Options:"
    echo "  --version <semver>     Version tag (e.g., v1.0.0) [required]"
    echo "  --set-latest           Also tag as 'latest' (default: false)"
    echo "  --template <path>      Custom template file (optional)"
    echo ""
    echo "Example:"
    echo "  $0 --version v1.0.0 --set-latest"
    echo "  $0 --version v1.1.0"
    exit 1
}

main() {
    local version=""
    local set_latest_flag=""
    local template_flag=""

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --version)
                version="$2"
                shift 2
                ;;
            --set-latest)
                set_latest_flag="--set-latest"
                shift
                ;;
            --template)
                template_flag="--template $2"
                shift 2
                ;;
            -h|--help)
                usage
                ;;
            *)
                log_error "Unknown option: $1"
                usage
                ;;
        esac
    done

    # Validate required arguments
    if [[ -z "${version}" ]]; then
        log_error "Version is required"
        usage
    fi

    log_info "Publishing content version: ${version}"

    # Step 1: Create content
    log_step "Step 1: Creating content"
    if ! "${SCRIPT_DIR}/create-content.sh" --version "${version}" ${template_flag}; then
        log_error "Failed to create content"
        exit 1
    fi

    # Step 2: Push artifact
    log_step "Step 2: Pushing artifact"
    local artifact_dir="${STAGING_DIR}/${version}"
    if ! "${SCRIPT_DIR}/push-artifact.sh" --file "${artifact_dir}" --version "${version}" ${set_latest_flag}; then
        log_error "Failed to push artifact"
        exit 1
    fi

    # Success
    echo ""
    log_info "✓ Content published successfully!"
    log_info "  Version: ${version}"
    log_info "  Artifact directory: ${artifact_dir}"

    if [[ -n "${set_latest_flag}" ]]; then
        log_info "  Tagged as: latest"
    fi

    echo ""
    log_info "Verify with:"
    log_info "  ${PROJECT_ROOT}/bin/oras repo tags localhost:5000/poc/content --plain-http"
}

main "$@"
