#!/usr/bin/env bash
set -euo pipefail

# install-oras.sh - Install ORAS CLI to project-local ./bin/ directory

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
BIN_DIR="${PROJECT_ROOT}/bin"
ORAS_VERSION="1.3.0"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $*"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $*"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $*"
}

# Detect architecture
detect_architecture() {
    local arch
    arch="$(uname -m)"
    case "${arch}" in
        x86_64|amd64)
            echo "amd64"
            ;;
        arm64|aarch64)
            echo "arm64"
            ;;
        *)
            log_error "Unsupported architecture: ${arch}"
            exit 1
            ;;
    esac
}

# Detect OS
detect_os() {
    local os
    os="$(uname -s)"
    case "${os}" in
        Darwin)
            echo "darwin"
            ;;
        Linux)
            echo "linux"
            ;;
        *)
            log_error "Unsupported OS: ${os}"
            exit 1
            ;;
    esac
}

main() {
    log_info "Starting ORAS CLI installation..."

    # Detect system
    local os arch
    os="$(detect_os)"
    arch="$(detect_architecture)"
    log_info "Detected system: ${os}/${arch}"

    # Construct download URL
    local download_url="https://github.com/oras-project/oras/releases/download/v${ORAS_VERSION}/oras_${ORAS_VERSION}_${os}_${arch}.tar.gz"
    log_info "Download URL: ${download_url}"

    # Create bin directory
    mkdir -p "${BIN_DIR}"

    # Check if already installed
    if [[ -f "${BIN_DIR}/oras" ]]; then
        local installed_version
        installed_version="$("${BIN_DIR}/oras" version 2>/dev/null | grep -oE 'v[0-9]+\.[0-9]+\.[0-9]+' || echo 'unknown')"
        if [[ "${installed_version}" == "v${ORAS_VERSION}" ]]; then
            log_info "ORAS v${ORAS_VERSION} is already installed at ${BIN_DIR}/oras"
            export ORAS="${BIN_DIR}/oras"
            log_info "Export ORAS variable: export ORAS=\"${BIN_DIR}/oras\""
            return 0
        else
            log_warn "Found existing ORAS ${installed_version}, upgrading to v${ORAS_VERSION}"
        fi
    fi

    # Download and extract
    local temp_dir
    temp_dir="$(mktemp -d)"
    trap 'rm -rf "${temp_dir}"' EXIT

    log_info "Downloading ORAS v${ORAS_VERSION}..."
    if ! curl -fsSL "${download_url}" -o "${temp_dir}/oras.tar.gz"; then
        log_error "Failed to download ORAS"
        exit 1
    fi

    log_info "Extracting archive..."
    if ! tar -xzf "${temp_dir}/oras.tar.gz" -C "${temp_dir}"; then
        log_error "Failed to extract archive"
        exit 1
    fi

    log_info "Installing to ${BIN_DIR}/oras..."
    mv "${temp_dir}/oras" "${BIN_DIR}/oras"
    chmod +x "${BIN_DIR}/oras"

    # Verify installation
    if [[ ! -f "${BIN_DIR}/oras" ]]; then
        log_error "Installation failed: binary not found"
        exit 1
    fi

    local installed_version
    installed_version="$("${BIN_DIR}/oras" version 2>/dev/null || echo 'unknown')"
    log_info "Successfully installed ORAS:"
    echo "${installed_version}"

    # Export variable
    export ORAS="${BIN_DIR}/oras"
    log_info ""
    log_info "Installation complete!"
    log_info "ORAS binary location: ${BIN_DIR}/oras"
    log_info ""
    log_info "To use ORAS in your scripts, add:"
    log_info "  export ORAS=\"${BIN_DIR}/oras\""
    log_info "  \${ORAS} --help"
}

main "$@"
