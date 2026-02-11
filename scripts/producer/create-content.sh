#!/usr/bin/env bash
set -euo pipefail

# create-content.sh - Generate versioned JSON content from template

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
TEMPLATE_FILE="${PROJECT_ROOT}/content/templates/content-template.json"
STAGING_DIR="${PROJECT_ROOT}/data/producer/staging"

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

usage() {
    echo "Usage: $0 --version <semver> [--template <path>]"
    echo ""
    echo "Options:"
    echo "  --version <semver>     Version tag (e.g., v1.0.0) [required]"
    echo "  --template <path>      Custom template file (default: content-template.json)"
    echo ""
    echo "Example:"
    echo "  $0 --version v1.0.0"
    exit 1
}

validate_version() {
    local version=$1
    if [[ ! "${version}" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        log_error "Invalid version format: ${version}"
        log_error "Expected format: v<major>.<minor>.<patch> (e.g., v1.0.0)"
        exit 1
    fi
}

generate_blob() {
    local output_file=$1
    local size_mb=1  # 1MB BLOB

    # Generate random data
    if ! dd if=/dev/urandom of="${output_file}" bs=1m count=${size_mb} 2>/dev/null; then
        log_error "Failed to generate BLOB file" >&2
        exit 1
    fi

    # Return size in bytes (macOS stat syntax)
    stat -f%z "${output_file}"
}

compute_blob_hash() {
    local blob_file=$1

    if [[ ! -f "${blob_file}" ]]; then
        log_error "BLOB file not found: ${blob_file}"
        exit 1
    fi

    # Compute SHA256 hash
    shasum -a 256 "${blob_file}" | awk '{print $1}'
}

generate_content() {
    local version=$1
    local template_file=$2
    local output_dir=$3

    if [[ ! -f "${template_file}" ]]; then
        log_error "Template file not found: ${template_file}"
        exit 1
    fi

    log_info "Generating content from template: ${template_file}"

    # Create version-specific directory
    mkdir -p "${output_dir}"

    # Generate values
    local uuid timestamp environment
    uuid="$(uuidgen | tr '[:upper:]' '[:lower:]')"
    timestamp="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    environment="${ENVIRONMENT:-development}"

    # Generate BLOB file first (needed for hash calculation)
    log_info "Generating BLOB file (1MB)..."
    local blob_file="${output_dir}/content.blob"
    local blob_size
    blob_size=$(generate_blob "${blob_file}")

    # Compute BLOB hash
    log_info "Computing BLOB hash..."
    local blob_hash
    blob_hash=$(compute_blob_hash "${blob_file}")

    log_info "  BLOB file created:"
    log_info "    Filename: content.blob"
    log_info "    Size: ${blob_size} bytes"
    log_info "    SHA256: ${blob_hash}"

    # Replace placeholders in template
    local content
    content="$(cat "${template_file}")"
    content="${content//\{\{UUID\}\}/${uuid}}"
    content="${content//\{\{VERSION\}\}/${version}}"
    content="${content//\{\{TIMESTAMP\}\}/${timestamp}}"
    content="${content//\{\{ENVIRONMENT\}\}/${environment}}"
    content="${content//\{\{BLOB_SIZE\}\}/${blob_size}}"
    content="${content//\{\{BLOB_HASH\}\}/${blob_hash}}"

    # Write JSON output
    local json_file="${output_dir}/content.json"
    echo "${content}" > "${json_file}"

    # Validate JSON
    if ! command -v python3 &> /dev/null; then
        log_error "python3 not found, cannot validate JSON"
        exit 1
    fi

    if ! python3 -m json.tool "${json_file}" > /dev/null 2>&1; then
        log_error "Generated content is not valid JSON"
        cat "${json_file}"
        exit 1
    fi

    log_info "Content generated successfully"
    log_info "  Version: ${version}"
    log_info "  UUID: ${uuid}"
    log_info "  Timestamp: ${timestamp}"
    log_info "  Environment: ${environment}"
    log_info "  Output directory: ${output_dir}"
    log_info "  Files: content.json, content.blob"
}

main() {
    local version=""
    local template="${TEMPLATE_FILE}"

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --version)
                version="$2"
                shift 2
                ;;
            --template)
                template="$2"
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

    validate_version "${version}"

    # Create staging directory
    mkdir -p "${STAGING_DIR}"

    # Generate content (creates version-specific directory)
    local output_dir="${STAGING_DIR}/${version}"
    generate_content "${version}" "${template}" "${output_dir}"

    echo ""
    log_info "Content ready for publishing:"
    log_info "  ${output_dir}/content.json"
    log_info "  ${output_dir}/content.blob"
}

main "$@"
