#!/usr/bin/env bash
set -euo pipefail

# pull-artifact.sh - Pull specific version from registry

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
CONFIG_FILE="${PROJECT_ROOT}/config/artifact-config.json"
STATE_FILE="${PROJECT_ROOT}/data/consumer/state/last-version.txt"
ARTIFACTS_DIR="${PROJECT_ROOT}/data/consumer/artifacts"
ORAS="${PROJECT_ROOT}/bin/oras"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $*"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $*"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $*"
}

usage() {
    echo "Usage: $0 --version <tag> [--output-dir <path>]"
    echo ""
    echo "Options:"
    echo "  --version <tag>        Version tag to pull (e.g., v1.0.0, latest) [required]"
    echo "  --output-dir <path>    Custom output directory (default: ./data/consumer/artifacts/<version>)"
    echo ""
    echo "Example:"
    echo "  $0 --version v1.0.0"
    echo "  $0 --version latest"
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

    REGISTRY_URL=$(python3 -c "import json; print(json.load(open('${CONFIG_FILE}'))['registry']['url'])")
    PLAIN_HTTP=$(python3 -c "import json; print(str(json.load(open('${CONFIG_FILE}'))['registry']['plain_http']).lower())")
    NAMESPACE=$(python3 -c "import json; print(json.load(open('${CONFIG_FILE}'))['repository']['namespace'])")
    REPO_NAME=$(python3 -c "import json; print(json.load(open('${CONFIG_FILE}'))['repository']['name'])")
}

has_integrity_section() {
    local json_file=$1

    # Check if integrity section exists and schema version is 2.0
    if python3 -c "import json, sys; d=json.load(open('${json_file}')); sys.exit(0 if 'integrity' in d and d.get('schema_version') == '2.0' else 1)" 2>/dev/null; then
        return 0
    else
        return 1
    fi
}

validate_blob_integrity() {
    local output_dir=$1
    local json_file=$2

    log_info "Validating BLOB integrity..."

    # Check if artifact has integrity section (schema v2.0)
    if ! has_integrity_section "${json_file}"; then
        log_warn "  Skipping validation (schema v1.0 - no integrity section)"
        return 0
    fi

    # Extract expected values from JSON
    local blob_filename expected_hash expected_size
    blob_filename=$(python3 -c "import json; print(json.load(open('${json_file}'))['integrity']['blob_file'])" 2>/dev/null)
    expected_hash=$(python3 -c "import json; print(json.load(open('${json_file}'))['integrity']['blob_sha256'])" 2>/dev/null)
    expected_size=$(python3 -c "import json; print(json.load(open('${json_file}'))['integrity']['blob_size_bytes'])" 2>/dev/null)

    local blob_file="${output_dir}/${blob_filename}"

    # Check BLOB file exists
    if [[ ! -f "${blob_file}" ]]; then
        log_error "BLOB file not found: ${blob_file}"
        log_error "  Expected file: ${blob_filename}"
        exit 1
    fi

    # Verify file size
    local actual_size
    actual_size=$(stat -f%z "${blob_file}")
    if [[ "${actual_size}" != "${expected_size}" ]]; then
        log_error "BLOB size validation FAILED!"
        log_error "  Expected: ${expected_size} bytes"
        log_error "  Actual:   ${actual_size} bytes"
        exit 1
    fi

    # Compute actual hash
    log_info "  Computing SHA256 hash..."
    local actual_hash
    actual_hash=$(shasum -a 256 "${blob_file}" | awk '{print $1}')

    # Compare hashes
    if [[ "${actual_hash}" != "${expected_hash}" ]]; then
        log_error "BLOB hash validation FAILED!"
        log_error "  Expected: ${expected_hash}"
        log_error "  Actual:   ${actual_hash}"
        log_error ""
        log_error "This indicates the BLOB has been corrupted or tampered with!"
        exit 1
    fi

    log_info "  ✓ BLOB integrity validated"
    log_info "    File: ${blob_filename}"
    log_info "    Size: ${actual_size} bytes"
    log_info "    SHA256: ${actual_hash}"
}

pull_artifact() {
    local version=$1
    local output_dir=$2

    local repository="${REGISTRY_URL}/${NAMESPACE}/${REPO_NAME}"
    local ref="${repository}:${version}"

    log_info "Pulling artifact from registry..."
    log_info "  Reference: ${ref}"
    log_info "  Output directory: ${output_dir}"

    # Create output directory
    mkdir -p "${output_dir}"

    # Build ORAS pull command
    local oras_args=(
        pull
        "${ref}"
        -o "${output_dir}"
    )

    if [[ "${PLAIN_HTTP}" == "true" ]]; then
        oras_args+=(--plain-http)
    fi

    # Execute pull
    local output
    if ! output=$("${ORAS}" "${oras_args[@]}" 2>&1); then
        log_error "Pull failed:"
        echo "${output}"
        exit 1
    fi

    log_info "Pull successful!"

    # Find and validate JSON files
    local json_files
    json_files=$(find "${output_dir}" -maxdepth 1 -name "*.json" -type f)

    if [[ -z "${json_files}" ]]; then
        log_error "No JSON files found in pulled artifact"
        exit 1
    fi

    # Validate and display content info
    for json_file in ${json_files}; do
        log_info "  File: $(basename "${json_file}")"

        # Validate JSON
        if ! python3 -m json.tool "${json_file}" > /dev/null 2>&1; then
            log_error "Invalid JSON content: ${json_file}"
            exit 1
        fi

        # Extract metadata if available
        if python3 -c "import json; d=json.load(open('${json_file}')); print('version' in d.get('metadata', {}))" 2>/dev/null | grep -q True; then
            local content_version
            content_version=$(python3 -c "import json; print(json.load(open('${json_file}'))['metadata']['version'])")
            log_info "  Content version: ${content_version}"
        fi

        # Validate BLOB integrity (if schema v2.0)
        echo ""
        validate_blob_integrity "${output_dir}" "${json_file}"
    done

    # Update state file
    echo ""
    mkdir -p "$(dirname "${STATE_FILE}")"
    echo "${version}" > "${STATE_FILE}"
    log_info "State updated: ${version}"

    echo ""
    log_info "✓ Artifact pulled and validated successfully!"
    log_info "  Location: ${output_dir}"

    # Count all files
    local file_count
    file_count=$(find "${output_dir}" -maxdepth 1 -type f | wc -l | tr -d ' ')
    log_info "  Files: ${file_count}"
}

main() {
    local version=""
    local output_dir=""

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --version)
                version="$2"
                shift 2
                ;;
            --output-dir)
                output_dir="$2"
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

    # Set default output directory if not specified
    if [[ -z "${output_dir}" ]]; then
        output_dir="${ARTIFACTS_DIR}/${version}"
    fi

    check_oras
    load_config
    pull_artifact "${version}" "${output_dir}"
}

main "$@"
