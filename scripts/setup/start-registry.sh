#!/usr/bin/env bash
set -euo pipefail

# start-registry.sh - Start Zot registry container for local testing

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
DATA_DIR="${PROJECT_ROOT}/data/registry"
CONTAINER_NAME="oras-poc-registry"
REGISTRY_PORT="5001"
ZOT_IMAGE="ghcr.io/project-zot/zot-linux-amd64:latest"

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

check_docker() {
    if ! command -v docker &> /dev/null; then
        log_error "Docker is not installed or not in PATH"
        exit 1
    fi

    if ! docker ps &> /dev/null; then
        log_error "Docker daemon is not running"
        log_info "Please start Docker (e.g., Rancher Desktop) and try again"
        exit 1
    fi
}

check_existing_container() {
    if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
        if docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
            log_warn "Container ${CONTAINER_NAME} is already running"
            log_info "Registry URL: http://localhost:${REGISTRY_PORT}"
            return 0
        else
            log_info "Removing stopped container ${CONTAINER_NAME}"
            docker rm "${CONTAINER_NAME}" > /dev/null
        fi
    fi
    return 1
}

start_registry() {
    log_info "Creating registry data directory: ${DATA_DIR}"
    mkdir -p "${DATA_DIR}"

    log_info "Pulling Zot registry image: ${ZOT_IMAGE}"
    if ! docker pull "${ZOT_IMAGE}"; then
        log_error "Failed to pull Zot image"
        exit 1
    fi

    log_info "Starting Zot registry container..."
    docker run -d \
        --name "${CONTAINER_NAME}" \
        -p "${REGISTRY_PORT}:5000" \
        -v "${DATA_DIR}:/var/lib/registry" \
        "${ZOT_IMAGE}" \
        serve /etc/zot/config.json

    log_info "Waiting for registry to be ready..."
    local max_attempts=30
    local attempt=0
    while [[ ${attempt} -lt ${max_attempts} ]]; do
        if curl -sf "http://localhost:${REGISTRY_PORT}/v2/" > /dev/null 2>&1; then
            log_info "Registry is ready!"
            return 0
        fi
        attempt=$((attempt + 1))
        sleep 1
    done

    log_error "Registry failed to start within ${max_attempts} seconds"
    docker logs "${CONTAINER_NAME}"
    exit 1
}

main() {
    log_info "Starting Zot registry for ORAS PoC..."

    check_docker

    if check_existing_container; then
        exit 0
    fi

    start_registry

    log_info ""
    log_info "Registry started successfully!"
    log_info "  Container name: ${CONTAINER_NAME}"
    log_info "  Registry URL: http://localhost:${REGISTRY_PORT}"
    log_info "  Data directory: ${DATA_DIR}"
    log_info ""
    log_info "To stop the registry, run:"
    log_info "  ${SCRIPT_DIR}/stop-registry.sh"
    log_info ""
    log_info "To view logs:"
    log_info "  docker logs ${CONTAINER_NAME}"
}

main "$@"
