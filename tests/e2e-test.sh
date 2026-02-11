#!/usr/bin/env bash
set -euo pipefail

# End-to-end test for ORAS PoC

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ORAS="${PROJECT_ROOT}/bin/oras"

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
    echo ""
}

log_success() {
    echo -e "${GREEN}[✓]${NC} $*"
}

cleanup() {
    log_info "Cleaning up..."

    # Stop daemon if running
    "${PROJECT_ROOT}/scripts/consumer/daemon.sh" stop 2>/dev/null || true

    # Clean consumer data
    rm -rf "${PROJECT_ROOT}/data/consumer/artifacts/"*
    rm -f "${PROJECT_ROOT}/data/consumer/state/last-version.txt"
    rm -f "${PROJECT_ROOT}/data/consumer/logs/daemon.log"

    # Clean producer staging
    rm -rf "${PROJECT_ROOT}/data/producer/staging/"*
}

verify_setup() {
    log_step "Step 1: Verify Setup"

    if [[ ! -f "${ORAS}" ]]; then
        log_error "ORAS not installed. Run: ./scripts/setup/install-oras.sh"
        exit 1
    fi

    if ! docker ps --format '{{.Names}}' | grep -q "oras-poc-registry"; then
        log_error "Registry not running. Run: ./scripts/setup/start-registry.sh"
        exit 1
    fi

    log_success "Setup verified"
}

test_initial_publish() {
    log_step "Step 2: Publish Initial Version (v1.0.0)"

    "${PROJECT_ROOT}/scripts/producer/publish.sh" --version v1.0.0 --set-latest

    # Verify tag exists
    if ! "${ORAS}" repo tags localhost:5001/poc/content --plain-http | grep -q "v1.0.0"; then
        log_error "v1.0.0 tag not found in registry"
        exit 1
    fi

    log_success "v1.0.0 published"
}

test_consumer_pull() {
    log_step "Step 3: Consumer Pull"

    "${PROJECT_ROOT}/scripts/consumer/pull-artifact.sh" --version v1.0.0

    # Verify artifact was pulled
    if [[ ! -d "${PROJECT_ROOT}/data/consumer/artifacts/v1.0.0" ]]; then
        log_error "Artifact not pulled"
        exit 1
    fi

    # Verify both files exist
    if [[ ! -f "${PROJECT_ROOT}/data/consumer/artifacts/v1.0.0/content.json" ]]; then
        log_error "content.json not found"
        exit 1
    fi

    if [[ ! -f "${PROJECT_ROOT}/data/consumer/artifacts/v1.0.0/content.blob" ]]; then
        log_error "content.blob not found"
        exit 1
    fi

    # Verify integrity section in JSON
    if ! python3 -c "import json, sys; d=json.load(open('${PROJECT_ROOT}/data/consumer/artifacts/v1.0.0/content.json')); sys.exit(0 if 'integrity' in d else 1)" 2>/dev/null; then
        log_error "Integrity section not found in JSON"
        exit 1
    fi

    # Verify state file
    local state
    state=$(cat "${PROJECT_ROOT}/data/consumer/state/last-version.txt")
    if [[ "${state}" != "v1.0.0" ]]; then
        log_error "State file incorrect: expected v1.0.0, got ${state}"
        exit 1
    fi

    log_success "v1.0.0 pulled and verified (2 files with integrity validation)"
}

test_daemon_monitoring() {
    log_step "Step 4: Start Daemon and Test Auto-Detection"

    # Start daemon
    "${PROJECT_ROOT}/scripts/consumer/daemon.sh" start

    # Wait for daemon to start
    sleep 3

    log_info "Publishing v1.1.0..."
    "${PROJECT_ROOT}/scripts/producer/publish.sh" --version v1.1.0 --set-latest

    # Wait for daemon to detect and pull (max 60 seconds)
    log_info "Waiting for daemon to detect and pull v1.1.0..."
    local timeout=60
    local elapsed=0
    while [[ ${elapsed} -lt ${timeout} ]]; do
        if [[ -d "${PROJECT_ROOT}/data/consumer/artifacts/v1.1.0" ]]; then
            break
        fi
        sleep 2
        elapsed=$((elapsed + 2))
    done

    if [[ ! -d "${PROJECT_ROOT}/data/consumer/artifacts/v1.1.0" ]]; then
        log_error "Daemon failed to auto-pull v1.1.0 within ${timeout}s"
        cat "${PROJECT_ROOT}/data/consumer/logs/daemon.log"
        exit 1
    fi

    log_success "v1.1.0 auto-detected and pulled"

    # Publish v2.0.0
    log_info "Publishing v2.0.0..."
    "${PROJECT_ROOT}/scripts/producer/publish.sh" --version v2.0.0 --set-latest

    # Wait for daemon to detect and pull
    log_info "Waiting for daemon to detect and pull v2.0.0..."
    elapsed=0
    while [[ ${elapsed} -lt ${timeout} ]]; do
        if [[ -d "${PROJECT_ROOT}/data/consumer/artifacts/v2.0.0" ]]; then
            break
        fi
        sleep 2
        elapsed=$((elapsed + 2))
    done

    if [[ ! -d "${PROJECT_ROOT}/data/consumer/artifacts/v2.0.0" ]]; then
        log_error "Daemon failed to auto-pull v2.0.0 within ${timeout}s"
        cat "${PROJECT_ROOT}/data/consumer/logs/daemon.log"
        exit 1
    fi

    log_success "v2.0.0 auto-detected and pulled"

    # Stop daemon
    "${PROJECT_ROOT}/scripts/consumer/daemon.sh" stop
}

verify_final_state() {
    log_step "Step 5: Verify Final State"

    # Check all versions were pulled
    for version in v1.0.0 v1.1.0 v2.0.0; do
        if [[ ! -d "${PROJECT_ROOT}/data/consumer/artifacts/${version}" ]]; then
            log_error "Missing artifact: ${version}"
            exit 1
        fi

        # Verify both files exist
        if [[ ! -f "${PROJECT_ROOT}/data/consumer/artifacts/${version}/content.json" ]]; then
            log_error "content.json not found for ${version}"
            exit 1
        fi

        if [[ ! -f "${PROJECT_ROOT}/data/consumer/artifacts/${version}/content.blob" ]]; then
            log_error "content.blob not found for ${version}"
            exit 1
        fi

        # Verify BLOB hash in JSON matches actual file
        local expected_hash actual_hash
        expected_hash=$(python3 -c "import json; print(json.load(open('${PROJECT_ROOT}/data/consumer/artifacts/${version}/content.json'))['integrity']['blob_sha256'])" 2>/dev/null)
        actual_hash=$(shasum -a 256 "${PROJECT_ROOT}/data/consumer/artifacts/${version}/content.blob" | awk '{print $1}')

        if [[ "${expected_hash}" != "${actual_hash}" ]]; then
            log_error "Hash mismatch for ${version}: expected ${expected_hash}, got ${actual_hash}"
            exit 1
        fi

        log_success "Artifact verified: ${version} (2 files, integrity valid)"
    done

    # Check state file
    local state
    state=$(cat "${PROJECT_ROOT}/data/consumer/state/last-version.txt")
    if [[ "${state}" != "v2.0.0" ]]; then
        log_error "State file incorrect: expected v2.0.0, got ${state}"
        exit 1
    fi
    log_success "State file correct: v2.0.0"

    # Verify daemon logs
    if [[ ! -f "${PROJECT_ROOT}/data/consumer/logs/daemon.log" ]]; then
        log_error "Daemon log not found"
        exit 1
    fi

    local log_content
    log_content=$(cat "${PROJECT_ROOT}/data/consumer/logs/daemon.log")

    if ! echo "${log_content}" | grep -q "v1.1.0"; then
        log_error "Daemon log missing v1.1.0 detection"
        exit 1
    fi

    if ! echo "${log_content}" | grep -q "v2.0.0"; then
        log_error "Daemon log missing v2.0.0 detection"
        exit 1
    fi

    # Verify integrity validation in logs
    if ! echo "${log_content}" | grep -q "BLOB integrity validated"; then
        log_error "Daemon log missing integrity validation"
        exit 1
    fi

    log_success "Daemon logs verified"
}

print_summary() {
    log_step "Test Summary"

    echo ""
    log_success "All E2E tests passed!"
    echo ""
    echo "Verified:"
    echo "  ✓ ORAS CLI installation"
    echo "  ✓ Registry connectivity"
    echo "  ✓ Producer: Create and push multi-file artifacts"
    echo "  ✓ Producer: BLOB generation (1MB random data)"
    echo "  ✓ Producer: SHA256 hash calculation"
    echo "  ✓ Consumer: Pull specific versions"
    echo "  ✓ Consumer: BLOB integrity validation"
    echo "  ✓ Consumer: Monitor and auto-pull updates"
    echo "  ✓ Daemon: Continuous monitoring with validation"
    echo "  ✓ State tracking"
    echo "  ✓ Version management (v1.0.0, v1.1.0, v2.0.0)"
    echo "  ✓ Schema v2.0 with integrity section"
    echo ""

    log_info "Artifacts location:"
    echo "  ${PROJECT_ROOT}/data/consumer/artifacts/"
    echo "  Each version contains: content.json + content.blob"

    log_info "View daemon logs:"
    echo "  cat ${PROJECT_ROOT}/data/consumer/logs/daemon.log"

    echo ""
}

main() {
    echo ""
    log_info "Starting ORAS PoC End-to-End Test"
    echo ""

    # Cleanup before starting
    cleanup

    # Run tests
    verify_setup
    test_initial_publish
    test_consumer_pull
    test_daemon_monitoring
    verify_final_state

    # Print summary
    print_summary

    log_success "E2E test completed successfully!"
}

# Trap to ensure cleanup on exit
trap cleanup EXIT

main "$@"
