#!/usr/bin/env bash
set -euo pipefail

# stop-registry.sh - Stop and optionally clean Zot registry container

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
DATA_DIR="${PROJECT_ROOT}/data/registry"
CONTAINER_NAME="oras-poc-registry"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $*"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $*"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $*"
}

usage() {
    echo "Usage: $0 [--clean]"
    echo ""
    echo "Options:"
    echo "  --clean    Remove all registry data (default: preserve data)"
    exit 1
}

stop_container() {
    if docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
        log_info "Stopping container ${CONTAINER_NAME}..."
        docker stop "${CONTAINER_NAME}" > /dev/null
        log_info "Container stopped"
    else
        log_warn "Container ${CONTAINER_NAME} is not running"
    fi

    if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
        log_info "Removing container ${CONTAINER_NAME}..."
        docker rm "${CONTAINER_NAME}" > /dev/null
        log_info "Container removed"
    fi
}

clean_data() {
    if [[ -d "${DATA_DIR}" ]]; then
        log_info "Removing registry data: ${DATA_DIR}"
        rm -rf "${DATA_DIR}"
        log_info "Data removed"
    else
        log_warn "Data directory does not exist: ${DATA_DIR}"
    fi
}

main() {
    local clean=false

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --clean)
                clean=true
                shift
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

    log_info "Stopping Zot registry..."

    # Check Docker is available
    if ! command -v docker &> /dev/null; then
        log_error "Docker is not installed or not in PATH"
        exit 1
    fi

    stop_container

    if [[ "${clean}" == true ]]; then
        clean_data
        log_info ""
        log_info "Registry stopped and all data cleaned"
    else
        log_info ""
        log_info "Registry stopped (data preserved)"
        log_info "To remove all data, run with --clean flag:"
        log_info "  $0 --clean"
    fi
}

main "$@"
