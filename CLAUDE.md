# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is an ORAS-based JSON Content Transfer proof-of-concept that demonstrates versioned JSON content distribution through OCI-compliant registries. The system consists of three main components:

1. **Infrastructure**: Zot registry (local OCI-compliant registry) + ORAS CLI
2. **Producer**: Scripts to create versioned JSON content and push as OCI artifacts
3. **Consumer**: Monitoring daemon that detects new versions and pulls updates

## Prerequisites

- macOS (Darwin)
- Docker or Rancher Desktop running
- Python 3 (for JSON parsing)
- Bash 4.0+
- Pipenv (for generating architecture diagrams, optional)
- Graphviz (for rendering diagrams: `brew install graphviz`, optional)

## Essential Commands

**Note**: This project has comprehensive Makefile targets. Run `make help` to see all available commands.

### Setup (First Time)
```bash
# Complete setup - install ORAS, start registry, verify
make setup

# Or step-by-step:
make install        # Install ORAS CLI to ./bin/
make start-registry # Start Zot registry on port 5001
make verify         # Verify all components working

# Direct script invocation:
./scripts/setup/install-oras.sh
./scripts/setup/start-registry.sh
./scripts/setup/verify-setup.sh
```

### Testing
```bash
# Run automated end-to-end test (validates entire workflow, ~2 min)
make test
# or: ./tests/e2e-test.sh

# Run interactive continuous demo (educational, shows real-time daemon monitoring, ~3 min)
make demo
# or: ./tests/continuous-demo.sh

# Individual test scenarios
./tests/test-scenarios/01-initial-publish.sh
./tests/test-scenarios/02-version-update.sh
./tests/test-scenarios/03-consumer-detection.sh
```

**E2E Test Validates**:
- ORAS CLI installation and registry health
- Publish v1.0.0, v1.1.0, v2.0.0 with version and latest tags
- Consumer pull, daemon auto-detection, and auto-pull
- State tracking and JSON validation
- Continuous monitoring (14+ poll cycles)

### Producer Operations
```bash
# Publish a new version
make publish V=v1.0.0
# or: ./scripts/producer/publish.sh --version v1.0.0 --set-latest

# Create content without pushing
./scripts/producer/create-content.sh --version v1.0.0

# Push existing artifact
./scripts/producer/push-artifact.sh --file ./data/producer/staging/v1.0.0.json --version v1.0.0 --set-latest
```

### Consumer Operations
```bash
# Pull specific version
make pull V=v1.0.0
# or: ./scripts/consumer/pull-artifact.sh --version v1.0.0

# Check for updates (single shot)
./scripts/consumer/monitor.sh
./scripts/consumer/monitor.sh --auto-pull

# Daemon management
make daemon-start    # Start continuous monitoring daemon
make daemon-stop     # Stop daemon
make daemon-status   # Check daemon status
# or: ./scripts/consumer/daemon.sh {start|stop|status|restart}

# View daemon logs
tail -f ./data/consumer/logs/daemon.log
```

### Registry Management
```bash
# List tags in registry
./bin/oras repo tags localhost:5001/poc/content --plain-http

# View manifest
./bin/oras manifest fetch localhost:5001/poc/content:v1.0.0 --plain-http

# Stop registry (preserve data)
./scripts/setup/stop-registry.sh

# Stop registry and clean all data
./scripts/setup/stop-registry.sh --clean
make clean
```

### Diagram Generation
```bash
# Generate architecture diagrams (requires pipenv and graphviz)
pipenv run python docs/generate_architecture_diagram.py
pipenv run python docs/generate_detailed_workflow.py
pipenv run python docs/generate_dataflow_diagram.py

# Output: PNG files in docs/ directory
# - oras_architecture.png (system components)
# - oras_workflow.png (8-phase workflow)
# - oras_dataflow.png (data lifecycle)
```

## Architecture & Key Concepts

### Data Flow
1. Producer generates JSON from template with variable substitution (UUID, VERSION, TIMESTAMP, ENVIRONMENT)
2. Content pushed to OCI registry as artifact with custom type: `application/vnd.poc.content.v1+json`
3. Artifacts tagged with semantic version (e.g., v1.0.0) and optionally as 'latest'
4. Consumer daemon polls registry every 30 seconds (configurable)
5. When new version detected, daemon automatically pulls it
6. State file tracks last pulled version for comparison

### Directory Structure
```
scripts/
├── setup/        # Infrastructure setup (ORAS, registry)
├── producer/     # Content creation and pushing
└── consumer/     # Monitoring and pulling

config/
├── artifact-config.json   # Producer/registry settings
└── consumer-config.json   # Monitoring/polling settings

content/
├── templates/             # JSON templates with variables
└── examples/              # Example versioned content

data/                      # Runtime data (gitignored)
├── registry/              # Zot storage
├── producer/staging/      # Staged content before push
└── consumer/
    ├── artifacts/         # Downloaded artifacts by version
    ├── state/             # Tracks last pulled version
    └── logs/              # Daemon logs

tests/
├── e2e-test.sh            # Automated end-to-end test
├── continuous-demo.sh     # Interactive demo
└── test-scenarios/        # Individual test scenarios
```

### Version Management
- All versions use semantic versioning: `v<major>.<minor>.<patch>` (e.g., v1.0.0)
- Special tag `latest` points to most recent version (use `--set-latest` flag when publishing)
- For guaranteed content accuracy, use digest-based references (immutable)
- Version comparison logic determines if new content is available

### Configuration Files
- **artifact-config.json**: Registry URL (localhost:5001), repository (poc/content), artifact type, annotations
- **consumer-config.json**: Poll interval (30s default), auto-pull flag, retry settings, logging config

### ORAS CLI
- Installed locally to `./bin/oras` (not in global PATH)
- All scripts use project-local binary
- Version 1.3.0, downloaded for macOS architecture (ARM64/AMD64)

### State Management
- Consumer tracks last pulled version in `./data/consumer/state/last-version.txt`
- Daemon uses this to detect new versions
- State updated after successful pull

### Daemon Behavior
- Polls registry at configurable interval (default: 30 seconds)
- Auto-pulls when new version detected (if auto_pull enabled)
- Exponential backoff on errors
- Graceful shutdown on SIGTERM/SIGINT
- PID file: `./data/consumer/daemon.pid`
- Log file: `./data/consumer/logs/daemon.log`

## Development Workflow

### Adding New Features to Scripts
- All bash scripts use `set -euo pipefail` for safety
- Color output helpers: `log_info`, `log_error`, `log_warn`, `log_step`
- Scripts are self-contained with usage functions
- Use `SCRIPT_DIR` and `PROJECT_ROOT` for path resolution

### Modifying Content Template
- Template location: `content/templates/content-template.json`
- Supported variables: `{{UUID}}`, `{{VERSION}}`, `{{TIMESTAMP}}`, `{{ENVIRONMENT}}`
- Variable substitution happens in `create-content.sh`
- JSON validation performed after substitution

### Testing Changes
- Always run `./tests/e2e-test.sh` after modifications
- Verify setup with `./scripts/setup/verify-setup.sh`
- Check individual components with test scenarios in `tests/test-scenarios/`

## Important Notes

### Port Configuration
- Registry runs on port 5001 (changed from 5000 due to macOS AirPlay conflict)
- macOS AirPlay Receiver uses port 5000 by default - disable it in System Settings → General → AirDrop & Handoff
- All scripts and configs use localhost:5001
- Plain HTTP (no TLS) for development
- If port issues persist, check with: `lsof -i :5001`

### Common Pitfalls
- ORAS CLI must be in `./bin/` (run install script if missing)
- Docker/Rancher Desktop must be running before starting registry
- Registry must be started before any push/pull operations
- Daemon requires registry to be running
- Version tags must include 'v' prefix (v1.0.0, not 1.0.0)

### File Permissions
- All scripts in `scripts/` directory should be executable
- Data directories are created automatically by scripts

### Cleanup
- `make clean` removes all runtime data but preserves configuration
- `--clean` flag with stop-registry removes registry data volume
- Stopping daemon doesn't delete logs or state files

## Troubleshooting

### Common Issues

1. **Registry won't start** - Check if Docker is running: `docker ps`
2. **Port conflict on 5001** - Check: `lsof -i :5001`, kill conflicting process or change port
3. **macOS Port 5000 conflict** - AirPlay Receiver uses port 5000. Disable in System Settings or use port 5001
4. **ORAS not found** - Run: `./scripts/setup/install-oras.sh`
5. **Daemon not detecting updates** - Check logs: `tail -f ./data/consumer/logs/daemon.log` and verify registry connectivity
6. **Permission denied** - Make scripts executable: `chmod +x ./scripts/**/*.sh`

### Diagnostic Commands
```bash
# Full diagnostic
./scripts/setup/verify-setup.sh

# Check daemon status
./scripts/consumer/daemon.sh status

# View daemon logs
tail -30 ./data/consumer/logs/daemon.log

# Check registry logs
docker logs oras-poc-registry

# Test registry connectivity
curl http://localhost:5001/v2/

# Clean restart
./scripts/consumer/daemon.sh stop
./scripts/setup/stop-registry.sh --clean
make clean
make setup
```

See docs/TROUBLESHOOTING.md for detailed troubleshooting guide.

## Security Context

This is a PoC with intentional limitations:
- Plain HTTP (no TLS)
- No authentication or authorization
- Local network only
- Development environment only

Do not use in production without implementing proper security measures (TLS, auth, RBAC, content signing, network isolation, audit logging).
