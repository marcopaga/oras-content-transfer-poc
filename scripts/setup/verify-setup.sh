#!/usr/bin/env bash
set -euo pipefail

# verify-setup.sh - Verify ORAS and registry setup

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
BIN_DIR="${PROJECT_ROOT}/bin"
ORAS="${BIN_DIR}/oras"
CONTAINER_NAME="oras-poc-registry"
REGISTRY_URL="localhost:5001"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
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

log_success() {
    echo -e "${GREEN}[✓]${NC} $*"
}

log_fail() {
    echo -e "${RED}[✗]${NC} $*"
}

section() {
    echo ""
    echo -e "${BLUE}===${NC} $* ${BLUE}===${NC}"
}

check_oras() {
    section "Checking ORAS CLI"

    if [[ ! -f "${ORAS}" ]]; then
        log_fail "ORAS CLI not found at ${ORAS}"
        log_info "Run: ${SCRIPT_DIR}/install-oras.sh"
        return 1
    fi

    if [[ ! -x "${ORAS}" ]]; then
        log_fail "ORAS CLI is not executable"
        return 1
    fi

    local version
    version="$("${ORAS}" version 2>/dev/null || echo 'unknown')"
    log_success "ORAS CLI installed: ${version}"
    log_info "Location: ${ORAS}"
    return 0
}

check_docker() {
    section "Checking Docker"

    if ! command -v docker &> /dev/null; then
        log_fail "Docker not found in PATH"
        return 1
    fi

    if ! docker ps &> /dev/null; then
        log_fail "Docker daemon not running"
        return 1
    fi

    local version
    version="$(docker --version)"
    log_success "Docker available: ${version}"
    return 0
}

check_registry() {
    section "Checking Registry"

    if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
        log_fail "Registry container not running"
        log_info "Run: ${SCRIPT_DIR}/start-registry.sh"
        return 1
    fi

    log_success "Container ${CONTAINER_NAME} is running"

    if ! curl -sf "http://${REGISTRY_URL}/v2/" > /dev/null 2>&1; then
        log_fail "Registry not responding at http://${REGISTRY_URL}"
        return 1
    fi

    log_success "Registry accessible at http://${REGISTRY_URL}"
    return 0
}

test_push_pull() {
    section "Testing Push/Pull"

    local test_repo="test/verify"
    local test_file="${PROJECT_ROOT}/data/verify-test.json"
    local test_content='{"test": "verification", "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"}'

    # Create test file
    echo "${test_content}" > "${test_file}"

    # Test push (use filename only, not absolute path)
    log_info "Pushing test artifact..."
    local test_filename
    test_filename="$(basename "${test_file}")"
    if ! (cd "$(dirname "${test_file}")" && "${ORAS}" push "${REGISTRY_URL}/${test_repo}:test" \
        --plain-http \
        --artifact-type "application/vnd.test+json" \
        "${test_filename}:application/json") > /dev/null 2>&1; then
        log_fail "Push failed"
        rm -f "${test_file}"
        return 1
    fi
    log_success "Push successful"

    # Test pull
    local pull_dir="${PROJECT_ROOT}/data/verify-pull"
    mkdir -p "${pull_dir}"
    log_info "Pulling test artifact..."
    if ! "${ORAS}" pull "${REGISTRY_URL}/${test_repo}:test" \
        --plain-http \
        -o "${pull_dir}" > /dev/null 2>&1; then
        log_fail "Pull failed"
        rm -f "${test_file}"
        rm -rf "${pull_dir}"
        return 1
    fi
    log_success "Pull successful"

    # Verify content
    if [[ -f "${pull_dir}/verify-test.json" ]]; then
        log_success "Artifact content verified"
    else
        log_fail "Artifact content not found"
        rm -f "${test_file}"
        rm -rf "${pull_dir}"
        return 1
    fi

    # Cleanup
    rm -f "${test_file}"
    rm -rf "${pull_dir}"
    return 0
}

print_summary() {
    section "Setup Summary"

    echo ""
    echo "Project Root:    ${PROJECT_ROOT}"
    echo "ORAS CLI:        ${ORAS}"
    echo "Registry URL:    http://${REGISTRY_URL}"
    echo "Container:       ${CONTAINER_NAME}"
    echo ""

    if [[ ${1:-0} -eq 0 ]]; then
        log_success "All checks passed! Setup is ready."
        echo ""
        log_info "Next steps:"
        log_info "  1. Publish content: ./scripts/producer/publish.sh --version v1.0.0 --set-latest"
        log_info "  2. List tags: ${ORAS} repo tags ${REGISTRY_URL}/poc/content --plain-http"
        log_info "  3. Pull content: ./scripts/consumer/pull-artifact.sh --version v1.0.0"
    else
        log_fail "Some checks failed. Please fix the issues above."
        echo ""
        log_info "Setup commands:"
        log_info "  Install ORAS: ${SCRIPT_DIR}/install-oras.sh"
        log_info "  Start registry: ${SCRIPT_DIR}/start-registry.sh"
    fi
    echo ""
}

main() {
    log_info "Verifying ORAS PoC setup..."

    local exit_code=0

    check_oras || exit_code=1
    check_docker || exit_code=1
    check_registry || exit_code=1

    if [[ ${exit_code} -eq 0 ]]; then
        test_push_pull || exit_code=1
    fi

    print_summary ${exit_code}

    exit ${exit_code}
}

main "$@"
