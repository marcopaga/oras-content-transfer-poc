#!/usr/bin/env bash
set -euo pipefail

# monitor.sh - Check for new versions in the registry (single-shot)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
CONFIG_FILE="${PROJECT_ROOT}/config/consumer-config.json"
STATE_FILE="${PROJECT_ROOT}/data/consumer/state/last-version.txt"
ORAS="${PROJECT_ROOT}/bin/oras"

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
    echo "Usage: $0 [--auto-pull]"
    echo ""
    echo "Options:"
    echo "  --auto-pull    Automatically pull new version if detected"
    echo ""
    echo "Example:"
    echo "  $0              # Just check for updates"
    echo "  $0 --auto-pull  # Check and auto-pull if new version found"
    exit 1
}

check_oras() {
    if [[ ! -f "${ORAS}" ]]; then
        log_error "ORAS CLI not found at ${ORAS}"
        log_error "Run: ${PROJECT_ROOT}/scripts/setup/install-oras.sh"
        exit 1
    fi
}

load_config() {
    if [[ ! -f "${CONFIG_FILE}" ]]; then
        log_error "Config file not found: ${CONFIG_FILE}"
        exit 1
    fi

    if ! command -v python3 &> /dev/null; then
        log_error "python3 not found, cannot parse config"
        exit 1
    fi

    REGISTRY_URL=$(python3 -c "import json; print(json.load(open('${CONFIG_FILE}'))['monitoring']['registry_url'])")
    REPOSITORY=$(python3 -c "import json; print(json.load(open('${CONFIG_FILE}'))['monitoring']['repository'])")
}

get_last_pulled_version() {
    mkdir -p "$(dirname "${STATE_FILE}")"

    if [[ -f "${STATE_FILE}" ]]; then
        cat "${STATE_FILE}"
    else
        echo ""
    fi
}

get_latest_version() {
    local repository="$1"

    # List all tags
    local tags_output
    if ! tags_output=$("${ORAS}" repo tags "${REGISTRY_URL}/${repository}" --plain-http 2>&1); then
        log_error "Failed to list tags:"
        echo "${tags_output}" >&2
        return 1
    fi

    # Filter for semver tags and sort
    local latest
    latest=$(echo "${tags_output}" | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1 || echo "")

    if [[ -z "${latest}" ]]; then
        log_warn "No versions found in registry"
        return 1
    fi

    echo "${latest}"
}

version_compare() {
    local v1=$1
    local v2=$2

    # Remove 'v' prefix
    v1=${v1#v}
    v2=${v2#v}

    if [[ "${v1}" == "${v2}" ]]; then
        echo "equal"
        return
    fi

    # Compare using sort -V
    local sorted
    sorted=$(printf "%s\n%s\n" "${v1}" "${v2}" | sort -V | head -1)

    if [[ "${sorted}" == "${v1}" ]]; then
        echo "less"
    else
        echo "greater"
    fi
}

main() {
    local auto_pull=false

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --auto-pull)
                auto_pull=true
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

    check_oras
    load_config

    local last_pulled
    local latest_version

    last_pulled=$(get_last_pulled_version)

    log_info "Checking for updates..."
    log_info "  Registry: ${REGISTRY_URL}"
    log_info "  Repository: ${REPOSITORY}"

    if [[ -n "${last_pulled}" ]]; then
        log_info "  Last pulled: ${last_pulled}"
    else
        log_info "  Last pulled: (none)"
    fi

    # Get latest version from registry
    if ! latest_version=$(get_latest_version "${REPOSITORY}"); then
        exit 1
    fi

    log_info "  Latest available: ${latest_version}"

    # Compare versions
    if [[ -z "${last_pulled}" ]]; then
        log_info "New version detected: ${latest_version} (first pull)"

        if [[ "${auto_pull}" == true ]]; then
            log_info "Auto-pulling version ${latest_version}..."
            if "${SCRIPT_DIR}/pull-artifact.sh" --version "${latest_version}"; then
                log_info "✓ Successfully pulled ${latest_version}"
            else
                log_error "Failed to pull ${latest_version}"
                exit 1
            fi
        else
            log_info "Run with --auto-pull to download automatically"
        fi
        exit 0
    fi

    local comparison
    comparison=$(version_compare "${last_pulled}" "${latest_version}")

    if [[ "${comparison}" == "less" ]]; then
        log_info "New version detected: ${latest_version}"

        if [[ "${auto_pull}" == true ]]; then
            log_info "Auto-pulling version ${latest_version}..."
            if "${SCRIPT_DIR}/pull-artifact.sh" --version "${latest_version}"; then
                log_info "✓ Successfully pulled ${latest_version}"
            else
                log_error "Failed to pull ${latest_version}"
                exit 1
            fi
        else
            log_info "Run with --auto-pull to download automatically"
        fi
    elif [[ "${comparison}" == "equal" ]]; then
        log_info "Already up to date (${latest_version})"
    else
        log_warn "Last pulled version (${last_pulled}) is newer than latest (${latest_version})"
        log_warn "This may indicate a registry issue or version rollback"
    fi
}

main "$@"
