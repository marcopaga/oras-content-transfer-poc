#!/usr/bin/env bash
set -euo pipefail

# daemon.sh - Continuous monitoring daemon for version updates

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
CONFIG_FILE="${PROJECT_ROOT}/config/consumer-config.json"
PID_FILE="${PROJECT_ROOT}/data/consumer/daemon.pid"
LOG_FILE="${PROJECT_ROOT}/data/consumer/logs/daemon.log"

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

log_daemon() {
    local timestamp
    timestamp=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    echo "[${timestamp}] $*" >> "${LOG_FILE}"
}

usage() {
    echo "Usage: $0 {start|stop|status|restart}"
    echo ""
    echo "Commands:"
    echo "  start      Start the monitoring daemon"
    echo "  stop       Stop the monitoring daemon"
    echo "  status     Check daemon status"
    echo "  restart    Restart the daemon"
    echo ""
    echo "Example:"
    echo "  $0 start"
    exit 1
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

    POLL_INTERVAL=$(python3 -c "import json; print(json.load(open('${CONFIG_FILE}'))['monitoring']['poll_interval_seconds'])")
    AUTO_PULL=$(python3 -c "import json; print(str(json.load(open('${CONFIG_FILE}'))['monitoring']['auto_pull']).lower())")
    MAX_ATTEMPTS=$(python3 -c "import json; print(json.load(open('${CONFIG_FILE}'))['retry']['max_attempts'])")
    BACKOFF_SECONDS=$(python3 -c "import json; print(json.load(open('${CONFIG_FILE}'))['retry']['backoff_seconds'])")
    BACKOFF_MULTIPLIER=$(python3 -c "import json; print(json.load(open('${CONFIG_FILE}'))['retry']['backoff_multiplier'])")
}

is_running() {
    if [[ ! -f "${PID_FILE}" ]]; then
        return 1
    fi

    local pid
    pid=$(cat "${PID_FILE}")

    if ps -p "${pid}" > /dev/null 2>&1; then
        return 0
    else
        # Stale PID file
        rm -f "${PID_FILE}"
        return 1
    fi
}

start_daemon() {
    if is_running; then
        local pid
        pid=$(cat "${PID_FILE}")
        log_error "Daemon is already running (PID: ${pid})"
        exit 1
    fi

    load_config

    # Create log directory
    mkdir -p "$(dirname "${LOG_FILE}")"
    mkdir -p "$(dirname "${PID_FILE}")"

    log_info "Starting monitoring daemon..."
    log_info "  Poll interval: ${POLL_INTERVAL} seconds"
    log_info "  Auto-pull: ${AUTO_PULL}"
    log_info "  Log file: ${LOG_FILE}"

    # Start daemon in background
    nohup bash -c "
        set -euo pipefail

        # Trap signals for graceful shutdown
        trap 'echo \"[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Daemon received shutdown signal\" >> \"${LOG_FILE}\"; exit 0' SIGTERM SIGINT

        echo \"[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Daemon started (PID: \$$)\" >> \"${LOG_FILE}\"
        echo \"[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Poll interval: ${POLL_INTERVAL}s, Auto-pull: ${AUTO_PULL}\" >> \"${LOG_FILE}\"

        consecutive_errors=0
        current_backoff=${BACKOFF_SECONDS}

        while true; do
            echo \"[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Checking for updates...\" >> \"${LOG_FILE}\"

            auto_pull_flag=\"\"
            if [[ \"${AUTO_PULL}\" == \"true\" ]]; then
                auto_pull_flag=\"--auto-pull\"
            fi

            if \"${SCRIPT_DIR}/monitor.sh\" \${auto_pull_flag} >> \"${LOG_FILE}\" 2>&1; then
                consecutive_errors=0
                current_backoff=${BACKOFF_SECONDS}
                sleep ${POLL_INTERVAL}
            else
                consecutive_errors=\$((consecutive_errors + 1))
                echo \"[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Error occurred (attempt \${consecutive_errors}/${MAX_ATTEMPTS})\" >> \"${LOG_FILE}\"

                if [[ \${consecutive_errors} -ge ${MAX_ATTEMPTS} ]]; then
                    echo \"[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Max retry attempts reached, using backoff: \${current_backoff}s\" >> \"${LOG_FILE}\"
                    sleep \${current_backoff}

                    # Exponential backoff with max limit
                    current_backoff=\$((current_backoff * ${BACKOFF_MULTIPLIER}))
                    if [[ \${current_backoff} -gt 60 ]]; then
                        current_backoff=60
                    fi

                    consecutive_errors=0
                else
                    sleep ${POLL_INTERVAL}
                fi
            fi
        done
    " > /dev/null 2>&1 &

    local daemon_pid=$!
    echo "${daemon_pid}" > "${PID_FILE}"

    # Wait a moment to ensure it started
    sleep 1

    if is_running; then
        log_info "✓ Daemon started successfully (PID: ${daemon_pid})"
        log_info ""
        log_info "Monitor logs with:"
        log_info "  tail -f ${LOG_FILE}"
    else
        log_error "Failed to start daemon"
        exit 1
    fi
}

stop_daemon() {
    if ! is_running; then
        log_warn "Daemon is not running"
        return 0
    fi

    local pid
    pid=$(cat "${PID_FILE}")

    log_info "Stopping daemon (PID: ${pid})..."

    # Send SIGTERM for graceful shutdown
    if kill -TERM "${pid}" 2>/dev/null; then
        # Wait for process to exit (max 10 seconds)
        local count=0
        while ps -p "${pid}" > /dev/null 2>&1 && [[ ${count} -lt 10 ]]; do
            sleep 1
            count=$((count + 1))
        done

        # Force kill if still running
        if ps -p "${pid}" > /dev/null 2>&1; then
            log_warn "Daemon did not stop gracefully, force killing..."
            kill -9 "${pid}" 2>/dev/null || true
        fi
    fi

    rm -f "${PID_FILE}"
    log_info "✓ Daemon stopped"
}

status_daemon() {
    if is_running; then
        local pid
        pid=$(cat "${PID_FILE}")
        log_info "Daemon is running (PID: ${pid})"

        if [[ -f "${LOG_FILE}" ]]; then
            log_info "Last log entries:"
            tail -5 "${LOG_FILE}" | sed 's/^/  /'
        fi
    else
        log_info "Daemon is not running"
    fi
}

restart_daemon() {
    log_info "Restarting daemon..."
    stop_daemon
    sleep 1
    start_daemon
}

main() {
    if [[ $# -eq 0 ]]; then
        usage
    fi

    local command=$1
    shift

    case "${command}" in
        start)
            start_daemon
            ;;
        stop)
            stop_daemon
            ;;
        status)
            status_daemon
            ;;
        restart)
            restart_daemon
            ;;
        -h|--help)
            usage
            ;;
        *)
            log_error "Unknown command: ${command}"
            usage
            ;;
    esac
}

main "$@"
