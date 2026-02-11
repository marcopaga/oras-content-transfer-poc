# ORAS-based JSON Content Transfer - PoC

A proof-of-concept implementation demonstrating versioned JSON content distribution through OCI-compliant registries using ORAS (OCI Registry as Storage).

## Overview

This PoC validates the concept of using ORAS for transferring versioned JSON content through OCI registries. It demonstrates:

- **Content Distribution**: Publishing JSON content as versioned OCI artifacts
- **Version Management**: Semantic versioning with immutable digests
- **Automated Monitoring**: Client-side detection of new versions
- **Content Retrieval**: Automatic pulling and reading of updated content

## Architecture

The implementation consists of three main components:

1. **Infrastructure**: Zot registry (local OCI-compliant registry) + ORAS CLI
2. **Producer**: Scripts to create versioned JSON content and push as OCI artifacts
3. **Consumer**: Monitoring daemon that detects new versions and pulls updates

### Architecture Diagrams

Comprehensive architecture diagrams are available in the [`docs/`](docs/) directory:

- **[Architecture Overview](docs/oras_architecture.png)**: Complete system architecture with all components and interactions
- **[Workflow Sequence](docs/oras_workflow.png)**: Step-by-step flow through 8 phases from setup to continuous operation
- **[Data Flow & State Management](docs/oras_dataflow.png)**: Data lifecycle and state transitions

See [docs/README.md](docs/README.md) for detailed diagram descriptions.

### Simple Overview

```
┌─────────────┐                    ┌──────────────┐                    ┌─────────────┐
│  Producer   │                    │     Zot      │                    │  Consumer   │
│             │                    │   Registry   │                    │             │
│ create.sh   │──── ORAS push ────▶│              │◀──── ORAS pull ────│ pull.sh     │
│ publish.sh  │                    │ localhost:   │                    │ monitor.sh  │
│             │                    │   5001       │                    │ daemon.sh   │
└─────────────┘                    └──────────────┘                    └─────────────┘
                                          │
                                          │ Stores:
                                          │ - poc/content:v1.0.0
                                          │ - poc/content:v1.1.0
                                          │ - poc/content:latest
```

## Directory Structure

```
content-transfer-with-oras/
├── README.md                         # This file
├── bin/
│   └── oras                          # ORAS CLI binary (gitignored)
├── scripts/
│   ├── setup/
│   │   ├── install-oras.sh           # Install ORAS CLI to ./bin/
│   │   ├── start-registry.sh         # Start Zot registry container
│   │   ├── stop-registry.sh          # Stop and cleanup registry
│   │   └── verify-setup.sh           # Verify all components
│   ├── producer/
│   │   ├── create-content.sh         # Generate versioned JSON
│   │   ├── push-artifact.sh          # Push artifact to registry
│   │   └── publish.sh                # Combined create + push
│   └── consumer/
│       ├── monitor.sh                # Single-shot version check
│       ├── pull-artifact.sh          # Pull specific version
│       └── daemon.sh                 # Continuous monitoring daemon
├── config/
│   ├── artifact-config.json          # Artifact type and registry settings
│   └── consumer-config.json          # Consumer polling configuration
├── content/
│   ├── templates/
│   │   └── content-template.json     # JSON content template
│   └── examples/
│       ├── v1.0.0.json               # Example versions
│       ├── v1.1.0.json
│       └── v2.0.0.json
├── data/                             # Runtime data (gitignored)
│   ├── registry/                     # Zot storage
│   ├── producer/staging/             # Staged content before push
│   └── consumer/
│       ├── artifacts/                # Downloaded artifacts
│       ├── state/                    # Track last pulled version
│       └── logs/                     # Consumer logs
├── tests/
│   ├── e2e-test.sh                   # Automated end-to-end test
│   ├── continuous-demo.sh            # Interactive continuous demo
│   └── test-scenarios/               # Individual test scenarios
└── docs/
    ├── DEMO.md                       # Demo guide and usage
    └── ... (other documentation)
```

## Prerequisites

- macOS (Darwin)
- Docker or Rancher Desktop running
- Python 3 (for JSON parsing)
- Bash 4.0+

## Quick Start

### 1. Setup Infrastructure

```bash
# Install ORAS CLI (project-local to ./bin/)
./scripts/setup/install-oras.sh

# Start Zot registry container
./scripts/setup/start-registry.sh

# Verify everything is working
./scripts/setup/verify-setup.sh
```

### 2. Publish Content (Producer)

```bash
# Publish version v1.0.0 and tag as latest
./scripts/producer/publish.sh --version v1.0.0 --set-latest

# Verify in registry
./bin/oras repo tags localhost:5001/poc/content --plain-http
```

### 3. Consume Content (Consumer)

```bash
# Pull specific version
./scripts/consumer/pull-artifact.sh --version v1.0.0

# Check for updates
./scripts/consumer/monitor.sh

# Start continuous monitoring daemon
./scripts/consumer/daemon.sh start

# View daemon logs
tail -f ./data/consumer/logs/daemon.log

# Stop daemon
./scripts/consumer/daemon.sh stop
```

### 4. Run Tests and Demos

```bash
# Option A: Interactive continuous demo (recommended for first-time users)
# Shows the complete workflow with real-time daemon monitoring
./tests/continuous-demo.sh

# Option B: Automated end-to-end test
# Fast validation of entire workflow
./tests/e2e-test.sh
```

**What's the difference?**
- **Continuous Demo**: Interactive, visual, educational (~3 min) - see [DEMO.md](docs/DEMO.md)
- **E2E Test**: Automated, minimal output, CI-friendly (~2 min)

## Detailed Usage

### Setup Scripts

#### install-oras.sh

Installs ORAS CLI to `./bin/oras` (project-local installation).

```bash
./scripts/setup/install-oras.sh
```

Features:
- Detects macOS architecture (ARM64/AMD64)
- Downloads ORAS v1.3.0 from GitHub releases
- Installs to `./bin/oras` (no global PATH modification)
- Verifies installation

#### start-registry.sh

Starts a Zot registry container for local testing.

```bash
./scripts/setup/start-registry.sh
```

Features:
- Pulls Zot registry image
- Starts container on port 5001
- Persists data to `./data/registry`
- Health check verification

#### stop-registry.sh

Stops the registry container.

```bash
# Stop but preserve data
./scripts/setup/stop-registry.sh

# Stop and remove all data
./scripts/setup/stop-registry.sh --clean
```

#### verify-setup.sh

Comprehensive verification of the setup.

```bash
./scripts/setup/verify-setup.sh
```

Checks:
- ORAS CLI installation
- Docker availability
- Registry connectivity
- Basic push/pull operation

### Producer Scripts

#### create-content.sh

Generates versioned JSON from template.

```bash
./scripts/producer/create-content.sh --version v1.0.0
./scripts/producer/create-content.sh --version v1.1.0 --template custom-template.json
```

Options:
- `--version <semver>`: Version tag (required, format: v1.0.0)
- `--template <path>`: Custom template file (optional)

Features:
- Template variable substitution (UUID, VERSION, TIMESTAMP, ENVIRONMENT)
- JSON validation
- Output to `./data/producer/staging/`

#### push-artifact.sh

Pushes artifact to OCI registry using ORAS.

```bash
./scripts/producer/push-artifact.sh --file ./data/producer/staging/v1.0.0.json --version v1.0.0 --set-latest
```

Options:
- `--file <path>`: Path to artifact file (required)
- `--version <tag>`: Version tag (required)
- `--set-latest`: Also tag as 'latest' (optional)

Features:
- Custom artifact type: `application/vnd.poc.content.v1+json`
- OCI annotations (version, created, authors, environment)
- Digest verification

#### publish.sh

Wrapper combining create + push operations.

```bash
./scripts/producer/publish.sh --version v1.0.0 --set-latest
./scripts/producer/publish.sh --version v1.1.0
```

Options:
- `--version <semver>`: Version tag (required)
- `--set-latest`: Also tag as 'latest' (optional)
- `--template <path>`: Custom template (optional)

### Consumer Scripts

#### pull-artifact.sh

Pulls specific version from registry.

```bash
./scripts/consumer/pull-artifact.sh --version v1.0.0
./scripts/consumer/pull-artifact.sh --version latest
./scripts/consumer/pull-artifact.sh --version v1.0.0 --output-dir /custom/path
```

Options:
- `--version <tag>`: Version tag to pull (required)
- `--output-dir <path>`: Custom output directory (optional)

Features:
- Downloads artifact to `./data/consumer/artifacts/<version>/`
- JSON validation
- Updates state file with last pulled version

#### monitor.sh

Single-shot version check.

```bash
# Just check for updates
./scripts/consumer/monitor.sh

# Check and auto-pull if new version found
./scripts/consumer/monitor.sh --auto-pull
```

Options:
- `--auto-pull`: Automatically pull new version if detected (optional)

Features:
- Compares latest registry version with last pulled version
- Semantic version comparison
- Optional auto-pull

#### daemon.sh

Continuous monitoring daemon.

```bash
# Start daemon
./scripts/consumer/daemon.sh start

# Check status
./scripts/consumer/daemon.sh status

# Stop daemon
./scripts/consumer/daemon.sh stop

# Restart daemon
./scripts/consumer/daemon.sh restart
```

Features:
- Polls registry every 30 seconds (configurable)
- Auto-pulls new versions when detected
- Exponential backoff on errors
- Graceful shutdown on SIGTERM/SIGINT
- Logs to `./data/consumer/logs/daemon.log`

## Configuration

### artifact-config.json

Producer configuration for artifact type and registry settings.

```json
{
  "registry": {
    "url": "localhost:5001",
    "plain_http": true
  },
  "repository": {
    "namespace": "poc",
    "name": "content"
  },
  "artifact": {
    "type": "application/vnd.poc.content.v1+json",
    "default_annotations": {
      "org.opencontainers.image.authors": "PoC Team",
      "com.poc.environment": "development"
    }
  }
}
```

### consumer-config.json

Consumer configuration for monitoring and polling.

```json
{
  "monitoring": {
    "enabled": true,
    "poll_interval_seconds": 30,
    "auto_pull": true,
    "registry_url": "localhost:5001",
    "repository": "poc/content"
  },
  "retry": {
    "max_attempts": 3,
    "backoff_seconds": 5,
    "backoff_multiplier": 2
  },
  "logging": {
    "level": "info",
    "file": "./data/consumer/logs/daemon.log"
  }
}
```

## Content Format

### Template Structure

```json
{
  "schema_version": "1.0",
  "metadata": {
    "content_id": "{{UUID}}",
    "version": "{{VERSION}}",
    "created_at": "{{TIMESTAMP}}",
    "created_by": "content-producer",
    "environment": "{{ENVIRONMENT}}",
    "description": "PoC content transfer payload"
  },
  "payload": {
    "type": "configuration",
    "data": {
      "settings": { /* ... */ },
      "content_items": [ /* ... */ ]
    }
  }
}
```

### Template Variables

- `{{UUID}}`: Auto-generated UUID (lowercase)
- `{{VERSION}}`: Version from `--version` argument
- `{{TIMESTAMP}}`: ISO 8601 timestamp (UTC)
- `{{ENVIRONMENT}}`: Environment variable or "development"

## Version Management

### Semantic Versioning

All versions follow semantic versioning: `v<major>.<minor>.<patch>`

Examples:
- `v1.0.0` - Initial release
- `v1.1.0` - Minor update (backward compatible)
- `v2.0.0` - Major update (breaking changes)

### Special Tags

- `latest`: Always points to the most recent version
- Use `--set-latest` when publishing to update the latest tag

### Immutable References

For guaranteed content accuracy, use digest-based references:

```bash
# List manifest with digest
./bin/oras manifest fetch localhost:5001/poc/content:v1.0.0 --plain-http | jq .

# Pull by digest
./bin/oras pull localhost:5001/poc/content@sha256:abc123... --plain-http
```

## Testing

### Manual Verification Workflow

```bash
# 1. Setup
./scripts/setup/install-oras.sh
./scripts/setup/start-registry.sh
./scripts/setup/verify-setup.sh

# 2. Producer: Publish v1.0.0
./scripts/producer/publish.sh --version v1.0.0 --set-latest

# 3. Verify in registry
./bin/oras repo tags localhost:5001/poc/content --plain-http

# 4. Consumer: Pull manually
./scripts/consumer/pull-artifact.sh --version v1.0.0

# 5. Consumer: Check for updates (should show none)
./scripts/consumer/monitor.sh

# 6. Producer: Publish v1.1.0
./scripts/producer/publish.sh --version v1.1.0 --set-latest

# 7. Consumer: Check again (should detect v1.1.0)
./scripts/consumer/monitor.sh --auto-pull

# 8. Verify pulled content
cat ./data/consumer/artifacts/v1.1.0/*.json

# 9. Start daemon for continuous monitoring
./scripts/consumer/daemon.sh start

# 10. Publish v2.0.0 (daemon should auto-detect)
./scripts/producer/publish.sh --version v2.0.0 --set-latest

# 11. Check daemon logs
tail -f ./data/consumer/logs/daemon.log

# 12. Stop daemon
./scripts/consumer/daemon.sh stop

# 13. Cleanup
./scripts/setup/stop-registry.sh --clean
```

### Automated E2E Test

```bash
./tests/e2e-test.sh
```

The E2E test verifies:
- ✅ ORAS CLI installation
- ✅ Zot registry running
- ✅ Producer can create and push artifacts
- ✅ Artifacts tagged with version and latest
- ✅ Consumer can pull specific versions
- ✅ Monitor script detects new versions
- ✅ Daemon automatically pulls updates
- ✅ State tracking works correctly
- ✅ All versions (v1.0.0, v1.1.0, v2.0.0) processed

### Test Scenarios

Individual test scenarios are available in `tests/test-scenarios/`:

```bash
# Test initial publish
./tests/test-scenarios/01-initial-publish.sh

# Test version update
./tests/test-scenarios/02-version-update.sh

# Test consumer detection
./tests/test-scenarios/03-consumer-detection.sh
```

## Troubleshooting

### ORAS CLI not found

```bash
# Install ORAS
./scripts/setup/install-oras.sh

# Verify installation
./bin/oras version
```

### Registry not responding

```bash
# Check if Docker is running
docker ps

# Check registry container
docker ps | grep oras-poc-registry

# View registry logs
docker logs oras-poc-registry

# Restart registry
./scripts/setup/stop-registry.sh
./scripts/setup/start-registry.sh
```

### Daemon not detecting updates

```bash
# Check daemon status
./scripts/consumer/daemon.sh status

# View daemon logs
tail -f ./data/consumer/logs/daemon.log

# Restart daemon
./scripts/consumer/daemon.sh restart
```

### Push/Pull failures

```bash
# Verify setup
./scripts/setup/verify-setup.sh

# Test registry connectivity
curl http://localhost:5001/v2/

# List available tags
./bin/oras repo tags localhost:5001/poc/content --plain-http
```

### Invalid JSON content

```bash
# Validate JSON file
python3 -m json.tool ./data/producer/staging/v1.0.0.json

# Check template syntax
cat ./content/templates/content-template.json | python3 -m json.tool
```

## Success Criteria

- ✅ ORAS CLI installed and verified
- ✅ Zot registry running and accessible on localhost:5001
- ✅ Producer can create and push versioned JSON artifacts
- ✅ Artifacts tagged with version and `latest`
- ✅ Consumer can pull specific versions by tag
- ✅ Monitor script detects new versions
- ✅ Daemon automatically pulls updates
- ✅ State tracking works correctly
- ✅ E2E test passes without manual intervention
- ✅ Content readable and valid JSON after pull

## Key Features Demonstrated

### 1. OCI Artifact Distribution

- Custom artifact type: `application/vnd.poc.content.v1+json`
- Standard OCI annotations
- Registry-agnostic (works with any OCI-compliant registry)

### 2. Version Management

- Semantic versioning (v1.0.0, v1.1.0, v2.0.0)
- Latest tag management
- Immutable digest references

### 3. Automated Content Delivery

- Polling-based monitoring (30s interval)
- Auto-pull on version detection
- Exponential backoff on errors
- Graceful daemon shutdown

### 4. State Management

- Persistent version tracking
- State file updates on pull
- Version comparison logic

### 5. Project-Local Installation

- No global binary installation
- All data within project directory
- Easy cleanup and portability

## Limitations & Future Enhancements

### Current Limitations

- Local registry only (localhost:5001)
- No authentication/authorization
- Polling-based (not push-based notifications)
- Single repository monitoring
- Basic error handling

### Future Enhancements

1. **Authentication**: Add support for authenticated registries
2. **Webhooks**: Implement webhook-based notifications instead of polling
3. **Signatures**: Use `oras attach` for signing artifacts and SBOMs
4. **Multi-repo**: Support monitoring multiple repositories
5. **Metrics**: Add Prometheus metrics for observability
6. **Containerization**: Docker images for producer/consumer
7. **Cloud Registries**: Support for Azure ACR, AWS ECR, Google GCR
8. **Content Validation**: Schema validation for JSON payloads
9. **Rollback**: Support for content rollback to previous versions
10. **Compression**: Artifact compression for large payloads

## Architecture Decisions

### Why ORAS?

- **Standard-based**: Uses OCI artifacts specification
- **Registry-agnostic**: Works with any OCI-compliant registry
- **Simple**: Single binary, no complex dependencies
- **Efficient**: Leverages existing registry infrastructure
- **Secure**: Can use registry authentication and TLS

### Why Polling vs Webhooks?

For this PoC, polling is simpler and more reliable:
- No external network requirements
- Works with any registry
- Easy to implement and test
- Configurable interval

For production, webhooks or registry notifications would be more efficient.

### Why Zot Registry?

- Lightweight and fast
- OCI-compliant
- Easy to run locally
- Good for development and testing

For production, consider:
- **Harbor**: Full-featured enterprise registry
- **Azure ACR**: Cloud-native, integrated with Azure
- **AWS ECR**: Integrated with AWS ecosystem
- **Google GCR**: Integrated with Google Cloud

## Security Considerations

### Current State (PoC)

- Plain HTTP (no TLS)
- No authentication
- Local network only
- Development environment only

### Production Recommendations

1. **TLS/HTTPS**: Enable TLS for all registry communication
2. **Authentication**: Use registry authentication (basic, token, or OAuth)
3. **Authorization**: Implement RBAC for repository access
4. **Content Trust**: Sign artifacts using Cosign or Notation
5. **Network Security**: Use private networks or VPNs
6. **Audit Logging**: Track all push/pull operations
7. **Vulnerability Scanning**: Scan content for security issues

## References

- [ORAS Project](https://oras.land/)
- [OCI Artifacts Specification](https://github.com/opencontainers/artifacts)
- [Zot Registry](https://zotregistry.io/)
- [OCI Distribution Specification](https://github.com/opencontainers/distribution-spec)
- [Semantic Versioning](https://semver.org/)

## License

This is a proof-of-concept implementation for demonstration purposes.

## Support

For issues or questions about this PoC:
1. Check the troubleshooting section
2. Review the test scripts for examples
3. Examine daemon logs for error details
4. Verify setup with `./scripts/setup/verify-setup.sh`

---

**Status**: ✅ Proof of Concept - Fully Functional

**Last Updated**: 2026-02-10
