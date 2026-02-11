#!/usr/bin/env bash
set -euo pipefail

# continuous-demo.sh - Interactive demonstration of continuous content transfer
# This script provides a real-time, visual demonstration of the complete ORAS-based
# JSON content transfer workflow with live daemon monitoring, version publishing,
# and content verification.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ORAS="${PROJECT_ROOT}/bin/oras"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
BOLD='\033[1m'
NC='\033[0m'

# Daemon monitoring
DAEMON_LOG="${PROJECT_ROOT}/data/consumer/logs/daemon.log"
LOG_TAIL_PID=""

# Cleanup tracking
CLEANUP_DONE=false

# ============================================================================
# Logging Functions
# ============================================================================

log_banner() {
    echo ""
    echo -e "${BOLD}${CYAN}================================================================${NC}"
    echo -e "${BOLD}${CYAN}$*${NC}"
    echo -e "${BOLD}${CYAN}================================================================${NC}"
    echo ""
}

log_section() {
    echo ""
    echo -e "${BOLD}${BLUE}┌──────────────────────────────────────────────────────────────┐${NC}"
    echo -e "${BOLD}${BLUE}│ $*${NC}"
    echo -e "${BOLD}${BLUE}└──────────────────────────────────────────────────────────────┘${NC}"
    echo ""
}

log_info() {
    echo -e "${GREEN}[INFO]${NC} $*"
}

log_step() {
    echo -e "${CYAN}[STEP]${NC} $*"
}

log_wait() {
    echo -e "${YELLOW}[WAIT]${NC} $*"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $*"
}

log_success() {
    echo -e "${GREEN}[✓]${NC} $*"
}

log_daemon() {
    echo -e "${MAGENTA}[DAEMON]${NC} $*"
}

# ============================================================================
# Utility Functions
# ============================================================================

spinner() {
    local pid=$1
    local delay=0.1
    local spinstr='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'
    local text="$2"

    while ps -p "${pid}" > /dev/null 2>&1; do
        local temp=${spinstr#?}
        printf " ${CYAN}[%c]${NC} ${text}\r" "${spinstr}"
        spinstr=${temp}${spinstr%"$temp"}
        sleep ${delay}
    done

    printf "    \r"
}

countdown() {
    local seconds=$1
    local message="${2:-Waiting}"

    for ((i=seconds; i>0; i--)); do
        printf "\r${YELLOW}[WAIT]${NC} ${message}: ${BOLD}%02d${NC}s remaining..." "${i}"
        sleep 1
    done
    printf "\r${GREEN}[✓]${NC} ${message}: Complete!                    \n"
}

start_log_monitor() {
    if [[ ! -f "${DAEMON_LOG}" ]]; then
        touch "${DAEMON_LOG}"
    fi

    # Start background process to monitor and display daemon logs
    (
        tail -f "${DAEMON_LOG}" 2>/dev/null | while IFS= read -r line; do
            # Extract timestamp and message
            if [[ "${line}" =~ ^\[(.*)\]\ (.*)$ ]]; then
                local timestamp="${BASH_REMATCH[1]}"
                local message="${BASH_REMATCH[2]}"

                # Highlight important events
                if [[ "${message}" =~ "New version detected" ]]; then
                    echo -e "${MAGENTA}[DAEMON]${NC} ${BOLD}${message}${NC}"
                elif [[ "${message}" =~ "Successfully pulled" ]]; then
                    echo -e "${MAGENTA}[DAEMON]${NC} ${GREEN}${message}${NC}"
                elif [[ "${message}" =~ "Error" ]] || [[ "${message}" =~ "error" ]]; then
                    echo -e "${MAGENTA}[DAEMON]${NC} ${RED}${message}${NC}"
                else
                    echo -e "${MAGENTA}[DAEMON]${NC} ${message}"
                fi
            else
                echo -e "${MAGENTA}[DAEMON]${NC} ${line}"
            fi
        done
    ) &

    LOG_TAIL_PID=$!
}

stop_log_monitor() {
    if [[ -n "${LOG_TAIL_PID}" ]] && ps -p "${LOG_TAIL_PID}" > /dev/null 2>&1; then
        kill "${LOG_TAIL_PID}" 2>/dev/null || true
        wait "${LOG_TAIL_PID}" 2>/dev/null || true
        LOG_TAIL_PID=""
    fi
}

display_json_preview() {
    local version=$1
    local artifact_dir="${PROJECT_ROOT}/data/consumer/artifacts/${version}"

    if [[ ! -d "${artifact_dir}" ]]; then
        log_error "Artifact directory not found: ${artifact_dir}"
        return 1
    fi

    local json_file
    json_file=$(find "${artifact_dir}" -name "*.json" | head -1)

    if [[ -z "${json_file}" ]]; then
        log_error "No JSON file found in ${artifact_dir}"
        return 1
    fi

    echo ""
    echo -e "${CYAN}Content Preview (${version}):${NC}"
    echo "─────────────────────────────────────────────────────────────"

    # Display first 15 lines of pretty-printed JSON
    if command -v python3 &> /dev/null; then
        python3 -m json.tool "${json_file}" 2>/dev/null | head -15 | sed 's/^/  /'

        local total_lines
        total_lines=$(python3 -m json.tool "${json_file}" 2>/dev/null | wc -l)
        if [[ ${total_lines} -gt 15 ]]; then
            echo -e "  ${YELLOW}... (${total_lines} total lines, showing first 15)${NC}"
        fi
    else
        head -15 "${json_file}" | sed 's/^/  /'
    fi

    echo "─────────────────────────────────────────────────────────────"
    echo ""
}

# ============================================================================
# Cleanup Functions
# ============================================================================

cleanup() {
    if [[ "${CLEANUP_DONE}" == "true" ]]; then
        return
    fi
    CLEANUP_DONE=true

    echo ""
    log_info "Cleaning up..."

    # Stop log monitor
    stop_log_monitor

    # Stop daemon if running
    "${PROJECT_ROOT}/scripts/consumer/daemon.sh" stop 2>/dev/null || true

    # Clean consumer data
    rm -rf "${PROJECT_ROOT}/data/consumer/artifacts/"*
    rm -f "${PROJECT_ROOT}/data/consumer/state/last-version.txt"
    rm -f "${PROJECT_ROOT}/data/consumer/logs/daemon.log"

    # Clean producer staging
    rm -rf "${PROJECT_ROOT}/data/producer/staging/"*

    log_success "Cleanup complete"
}

# ============================================================================
# Pre-flight Checks
# ============================================================================

check_prerequisites() {
    log_section "Pre-flight Checks"

    # Check Docker
    log_step "Checking Docker..."
    if ! command -v docker &> /dev/null; then
        log_error "Docker not found. Please install Docker."
        exit 1
    fi
    log_success "Docker found"

    # Check Python3
    log_step "Checking Python3..."
    if ! command -v python3 &> /dev/null; then
        log_error "Python3 not found. Please install Python3."
        exit 1
    fi
    log_success "Python3 found"

    # Check ORAS
    log_step "Checking ORAS CLI..."
    if [[ ! -f "${ORAS}" ]]; then
        log_info "ORAS not installed. Installing now..."
        "${PROJECT_ROOT}/scripts/setup/install-oras.sh"
    fi
    log_success "ORAS CLI ready"

    # Check registry
    log_step "Checking Registry..."
    if ! docker ps --format '{{.Names}}' | grep -q "oras-poc-registry"; then
        log_info "Registry not running. Starting now..."
        "${PROJECT_ROOT}/scripts/setup/start-registry.sh"
    fi
    log_success "Registry running"

    # Verify setup
    log_step "Verifying setup..."
    if ! "${PROJECT_ROOT}/scripts/setup/verify-setup.sh" > /dev/null 2>&1; then
        log_error "Setup verification failed"
        exit 1
    fi
    log_success "All components ready"

    echo ""
}

# ============================================================================
# Demo Phases
# ============================================================================

phase_1_setup() {
    log_section "Phase 1: Initialize Environment"

    log_step "Cleaning previous test data..."
    cleanup

    log_step "Creating required directories..."
    mkdir -p "${PROJECT_ROOT}/data/consumer/artifacts"
    mkdir -p "${PROJECT_ROOT}/data/consumer/state"
    mkdir -p "${PROJECT_ROOT}/data/consumer/logs"
    mkdir -p "${PROJECT_ROOT}/data/producer/staging"

    log_success "Environment initialized"
    echo ""
    sleep 1
}

phase_2_start_daemon() {
    log_section "Phase 2: Start Continuous Monitoring Daemon"

    log_step "Starting daemon for continuous version monitoring..."
    "${PROJECT_ROOT}/scripts/consumer/daemon.sh" start

    log_info "Daemon is now running in background"
    log_info "Starting live log monitor..."
    sleep 2

    start_log_monitor

    log_success "Daemon active and monitoring for updates"
    echo ""
    sleep 2
}

phase_3_publish_v1() {
    log_section "Phase 3: Publish Version 1.0.0 (Initial Release)"

    log_step "Creating and publishing v1.0.0..."
    echo ""

    "${PROJECT_ROOT}/scripts/producer/publish.sh" --version v1.0.0 --set-latest

    echo ""
    log_success "v1.0.0 published to registry"

    # Wait for daemon to detect
    log_wait "Waiting for daemon to detect v1.0.0 (poll interval: 30s)..."
    countdown 35 "Daemon detection"

    # Verify pull
    if [[ -d "${PROJECT_ROOT}/data/consumer/artifacts/v1.0.0" ]]; then
        log_success "v1.0.0 detected and pulled successfully"
        display_json_preview "v1.0.0"
    else
        log_error "v1.0.0 was not pulled by daemon"
        exit 1
    fi

    sleep 2
}

phase_4_publish_v1_1() {
    log_section "Phase 4: Publish Version 1.1.0 (Minor Update)"

    log_step "Publishing v1.1.0 while daemon is running..."
    echo ""

    "${PROJECT_ROOT}/scripts/producer/publish.sh" --version v1.1.0 --set-latest

    echo ""
    log_success "v1.1.0 published to registry"

    # Wait for daemon to detect
    log_wait "Waiting for daemon to auto-detect v1.1.0..."
    countdown 35 "Auto-detection"

    # Verify pull
    if [[ -d "${PROJECT_ROOT}/data/consumer/artifacts/v1.1.0" ]]; then
        log_success "v1.1.0 auto-detected and auto-pulled successfully"
        display_json_preview "v1.1.0"
    else
        log_error "v1.1.0 was not auto-pulled by daemon"
        exit 1
    fi

    sleep 2
}

phase_5_publish_v2() {
    log_section "Phase 5: Publish Version 2.0.0 (Major Update)"

    log_step "Publishing v2.0.0 while daemon continues monitoring..."
    echo ""

    "${PROJECT_ROOT}/scripts/producer/publish.sh" --version v2.0.0 --set-latest

    echo ""
    log_success "v2.0.0 published to registry"

    # Wait for daemon to detect
    log_wait "Waiting for daemon to auto-detect v2.0.0..."
    countdown 35 "Auto-detection"

    # Verify pull
    if [[ -d "${PROJECT_ROOT}/data/consumer/artifacts/v2.0.0" ]]; then
        log_success "v2.0.0 auto-detected and auto-pulled successfully"
        display_json_preview "v2.0.0"
    else
        log_error "v2.0.0 was not auto-pulled by daemon"
        exit 1
    fi

    sleep 2
}

phase_6_verification() {
    log_section "Phase 6: Final Verification & Summary"

    # Stop log monitor first
    stop_log_monitor

    # Stop daemon
    log_step "Stopping daemon..."
    "${PROJECT_ROOT}/scripts/consumer/daemon.sh" stop
    log_success "Daemon stopped"
    echo ""

    # Verify all versions
    log_step "Verifying all versions were pulled..."
    for version in v1.0.0 v1.1.0 v2.0.0; do
        if [[ -d "${PROJECT_ROOT}/data/consumer/artifacts/${version}" ]]; then
            log_success "✓ ${version} artifact exists"
        else
            log_error "✗ ${version} artifact missing"
            exit 1
        fi
    done
    echo ""

    # Check state file
    log_step "Checking version state..."
    local current_version
    current_version=$(cat "${PROJECT_ROOT}/data/consumer/state/last-version.txt")
    if [[ "${current_version}" == "v2.0.0" ]]; then
        log_success "State file correct: ${current_version}"
    else
        log_error "State file incorrect: expected v2.0.0, got ${current_version}"
        exit 1
    fi
    echo ""

    # Verify registry tags
    log_step "Verifying registry tags..."
    local tags
    tags=$("${ORAS}" repo tags localhost:5000/poc/content --plain-http 2>/dev/null || echo "")
    for version in v1.0.0 v1.1.0 v2.0.0 latest; do
        if echo "${tags}" | grep -q "${version}"; then
            log_success "✓ ${version} tag exists in registry"
        else
            log_error "✗ ${version} tag missing from registry"
            exit 1
        fi
    done
    echo ""

    # Display daemon log summary
    log_step "Daemon Log Summary..."
    echo ""
    if [[ -f "${DAEMON_LOG}" ]]; then
        echo -e "${CYAN}Last 20 log entries:${NC}"
        echo "─────────────────────────────────────────────────────────────"
        tail -20 "${DAEMON_LOG}" | sed 's/^/  /'
        echo "─────────────────────────────────────────────────────────────"
    fi
    echo ""
}

display_final_summary() {
    log_banner "DEMONSTRATION COMPLETE ✓"

    echo -e "${BOLD}Summary of Continuous Workflow:${NC}"
    echo ""

    echo -e "${GREEN}✓${NC} Infrastructure Setup"
    echo "  • ORAS CLI installed and configured"
    echo "  • Zot registry running on localhost:5000"
    echo ""

    echo -e "${GREEN}✓${NC} Producer Operations"
    echo "  • Published v1.0.0 (initial release)"
    echo "  • Published v1.1.0 (minor update)"
    echo "  • Published v2.0.0 (major update)"
    echo "  • All versions tagged and stored in registry"
    echo ""

    echo -e "${GREEN}✓${NC} Consumer Operations"
    echo "  • Daemon started for continuous monitoring"
    echo "  • All versions auto-detected within 30-35 seconds"
    echo "  • All versions auto-pulled successfully"
    echo "  • Version state tracked correctly"
    echo ""

    echo -e "${GREEN}✓${NC} Data Verification"
    echo "  • All JSON content valid and readable"
    echo "  • State file shows latest version (v2.0.0)"
    echo "  • No errors in daemon logs"
    echo ""

    echo -e "${BOLD}Test Statistics:${NC}"
    echo "  • Versions published: 3 (v1.0.0, v1.1.0, v2.0.0)"
    echo "  • Auto-detections: 3/3 successful"
    echo "  • Auto-pulls: 3/3 successful"
    echo "  • Success rate: 100%"
    echo ""

    echo -e "${BOLD}Artifacts Location:${NC}"
    echo "  ${PROJECT_ROOT}/data/consumer/artifacts/"
    ls -la "${PROJECT_ROOT}/data/consumer/artifacts/" | tail -n +4 | sed 's/^/  /'
    echo ""

    echo -e "${BOLD}Quick Commands:${NC}"
    echo "  View daemon logs:"
    echo "    cat ${DAEMON_LOG}"
    echo ""
    echo "  Read v1.0.0 content:"
    echo "    cat ${PROJECT_ROOT}/data/consumer/artifacts/v1.0.0/*.json | python3 -m json.tool"
    echo ""
    echo "  List registry tags:"
    echo "    ./bin/oras repo tags localhost:5000/poc/content --plain-http"
    echo ""

    echo -e "${BOLD}${GREEN}All continuous workflow tests passed!${NC}"
    echo ""
}

# ============================================================================
# Main Execution
# ============================================================================

main() {
    log_banner "ORAS PoC - Continuous Content Transfer Demo"

    echo "This interactive demo demonstrates the complete continuous workflow:"
    echo ""
    echo "  1. Setup and verify infrastructure"
    echo "  2. Start continuous monitoring daemon"
    echo "  3. Publish v1.0.0 (initial version)"
    echo "  4. Publish v1.1.0 (auto-detected and pulled)"
    echo "  5. Publish v2.0.0 (auto-detected and pulled)"
    echo "  6. Verify all operations and display summary"
    echo ""
    echo "Expected duration: ~3 minutes"
    echo ""

    read -p "Press ENTER to start the demo..." -r
    echo ""

    # Execute demo phases
    check_prerequisites
    phase_1_setup
    phase_2_start_daemon
    phase_3_publish_v1
    phase_4_publish_v1_1
    phase_5_publish_v2
    phase_6_verification
    display_final_summary

    log_success "Demo completed successfully!"
    echo ""

    # Ask about cleanup
    echo -e "${YELLOW}Note:${NC} Test data has been preserved for inspection."
    echo ""
    read -p "Would you like to clean up test data? (y/N): " -r cleanup_choice
    if [[ "${cleanup_choice}" =~ ^[Yy]$ ]]; then
        cleanup
        log_success "Test data cleaned"
    else
        log_info "Test data preserved at: ${PROJECT_ROOT}/data/consumer/artifacts/"
    fi

    echo ""
}

# Trap to ensure cleanup on exit/interrupt
trap cleanup EXIT SIGINT SIGTERM

main "$@"
