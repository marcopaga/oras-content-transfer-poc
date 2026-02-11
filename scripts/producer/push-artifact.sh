#!/usr/bin/env bash
set -euo pipefail

# push-artifact.sh - Push artifact to OCI registry using ORAS

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
CONFIG_FILE="${PROJECT_ROOT}/config/artifact-config.json"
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

usage() {
    echo "Usage: $0 --file <path> --version <tag> [--set-latest]"
    echo ""
    echo "Options:"
    echo "  --file <path>          Path to the artifact directory [required]"
    echo "  --version <tag>        Version tag (e.g., v1.0.0) [required]"
    echo "  --set-latest           Also tag as 'latest' (default: false)"
    echo ""
    echo "Example:"
    echo "  $0 --file ./data/producer/staging/v1.0.0 --version v1.0.0 --set-latest"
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

    # Parse config using python
    REGISTRY_URL=$(python3 -c "import json; print(json.load(open('${CONFIG_FILE}'))['registry']['url'])")
    PLAIN_HTTP=$(python3 -c "import json; print(str(json.load(open('${CONFIG_FILE}'))['registry']['plain_http']).lower())")
    NAMESPACE=$(python3 -c "import json; print(json.load(open('${CONFIG_FILE}'))['repository']['namespace'])")
    REPO_NAME=$(python3 -c "import json; print(json.load(open('${CONFIG_FILE}'))['repository']['name'])")
    ARTIFACT_TYPE=$(python3 -c "import json; print(json.load(open('${CONFIG_FILE}'))['artifact']['type'])")
}

push_artifact() {
    local file=$1
    local version=$2
    local set_latest=$3

    # Validate directory input
    if [[ ! -d "${file}" ]]; then
        log_error "Artifact directory not found: ${file}"
        exit 1
    fi

    # Validate required files exist
    if [[ ! -f "${file}/content.json" ]]; then
        log_error "content.json not found in artifact directory: ${file}"
        exit 1
    fi

    if [[ ! -f "${file}/content.blob" ]]; then
        log_error "content.blob not found in artifact directory: ${file}"
        exit 1
    fi

    local repository="${REGISTRY_URL}/${NAMESPACE}/${REPO_NAME}"
    local ref="${repository}:${version}"
    local timestamp
    timestamp="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

    log_info "Pushing multi-file artifact to registry..."
    log_info "  Repository: ${repository}"
    log_info "  Version: ${version}"
    log_info "  Artifact type: ${ARTIFACT_TYPE}"
    log_info "  Files: content.json, content.blob"

    # Build ORAS command (with multi-file support)
    local oras_args=(
        push
        "${ref}"
        --artifact-type "${ARTIFACT_TYPE}"
        --annotation "org.opencontainers.image.created=${timestamp}"
        --annotation "org.opencontainers.image.version=${version}"
        --annotation "org.opencontainers.image.authors=PoC Team"
        --annotation "com.poc.environment=${ENVIRONMENT:-development}"
        "content.json:application/json"
        "content.blob:application/octet-stream"
    )

    if [[ "${PLAIN_HTTP}" == "true" ]]; then
        oras_args+=(--plain-http)
    fi

    # Execute push (change to artifact directory for relative paths)
    local output
    if ! output=$(cd "${file}" && "${ORAS}" "${oras_args[@]}" 2>&1); then
        log_error "Push failed:"
        echo "${output}"
        exit 1
    fi

    # Extract digest
    local digest
    digest=$(echo "${output}" | grep -oE 'sha256:[a-f0-9]{64}' | head -1 || echo "unknown")

    log_info "Push successful!"
    log_info "  Digest: ${digest}"
    log_info "  Reference: ${ref}"

    # Tag as latest if requested
    if [[ "${set_latest}" == true ]]; then
        log_info "Tagging as 'latest'..."
        local latest_ref="${repository}:latest"

        # Use oras cp to copy the tag
        local cp_args=(cp "${ref}" "${latest_ref}")
        if [[ "${PLAIN_HTTP}" == "true" ]]; then
            cp_args+=(--plain-http)
        fi

        if ! "${ORAS}" "${cp_args[@]}" 2>/dev/null; then
            # Fallback: push again with latest tag from the artifact directory
            local push_latest_args=(
                push
                "${latest_ref}"
                --artifact-type "${ARTIFACT_TYPE}"
                --annotation "org.opencontainers.image.created=${timestamp}"
                --annotation "org.opencontainers.image.version=${version}"
                --annotation "org.opencontainers.image.authors=PoC Team"
                --annotation "com.poc.environment=${ENVIRONMENT:-development}"
                "content.json:application/json"
                "content.blob:application/octet-stream"
            )
            if [[ "${PLAIN_HTTP}" == "true" ]]; then
                push_latest_args+=(--plain-http)
            fi

            if ! (cd "${file}" && "${ORAS}" "${push_latest_args[@]}") > /dev/null 2>&1; then
                log_error "Failed to tag as latest"
                exit 1
            fi
        fi

        log_info "Tagged as: ${latest_ref}"
    fi

    echo ""
    log_info "Artifact published successfully!"
    log_info "  Version tag: ${ref}"
    if [[ "${set_latest}" == true ]]; then
        log_info "  Latest tag: ${repository}:latest"
    fi
    log_info "  Digest: ${digest}"
}

main() {
    local file=""
    local version=""
    local set_latest=false

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --file)
                file="$2"
                shift 2
                ;;
            --version)
                version="$2"
                shift 2
                ;;
            --set-latest)
                set_latest=true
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

    # Validate required arguments
    if [[ -z "${file}" ]] || [[ -z "${version}" ]]; then
        log_error "Both --file and --version are required"
        usage
    fi

    check_oras
    load_config
    push_artifact "${file}" "${version}" "${set_latest}"
}

main "$@"
