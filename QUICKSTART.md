# Quick Start Guide

Get the ORAS PoC up and running in 5 minutes.

## Prerequisites Check

```bash
# Verify Docker is running
docker ps

# Verify Python 3 is available
python3 --version
```

## Step 1: Setup (2 minutes)

```bash
# Install ORAS CLI
./scripts/setup/install-oras.sh

# Start local registry
./scripts/setup/start-registry.sh

# Verify everything works
./scripts/setup/verify-setup.sh
```

Expected output: All checks should pass ✓

## Step 2: Run E2E Test (3 minutes)

```bash
# Run automated end-to-end test
./tests/e2e-test.sh
```

This will:
- Publish v1.0.0
- Start consumer daemon
- Publish v1.1.0 and v2.0.0
- Verify daemon auto-detects and pulls updates
- Stop daemon and verify all versions were pulled

Expected output: "All E2E tests passed!"

## Step 3: Manual Experimentation

```bash
# Publish a new version
./scripts/producer/publish.sh --version v3.0.0 --set-latest

# List all versions in registry
./bin/oras repo tags localhost:5000/poc/content --plain-http

# Pull specific version
./scripts/consumer/pull-artifact.sh --version v3.0.0

# View pulled content
cat ./data/consumer/artifacts/v3.0.0/*.json | python3 -m json.tool
```

## Monitoring in Action

Terminal 1 - Start daemon:
```bash
./scripts/consumer/daemon.sh start
tail -f ./data/consumer/logs/daemon.log
```

Terminal 2 - Publish updates:
```bash
# Wait 5 seconds between each
./scripts/producer/publish.sh --version v4.0.0 --set-latest
sleep 5
./scripts/producer/publish.sh --version v4.1.0 --set-latest
```

Watch Terminal 1 - you'll see the daemon detect and auto-pull each version!

## Cleanup

```bash
# Stop daemon
./scripts/consumer/daemon.sh stop

# Stop registry (preserves data)
./scripts/setup/stop-registry.sh

# Stop registry and remove all data
./scripts/setup/stop-registry.sh --clean
```

## Next Steps

- Read [README.md](README.md) for detailed documentation
- Explore configuration files in `config/`
- Customize content template in `content/templates/`
- Review individual scripts in `scripts/`

## Common Issues

**"Docker daemon not running"**
- Start Docker or Rancher Desktop

**"ORAS not found"**
- Run `./scripts/setup/install-oras.sh`

**"Registry not responding"**
- Run `./scripts/setup/start-registry.sh`
- Check with `docker ps | grep oras-poc-registry`

## Success!

If all tests pass, you have a working ORAS-based content distribution system!

The PoC demonstrates:
- ✅ Version management
- ✅ Automated content delivery
- ✅ Registry-based distribution
- ✅ Consumer auto-detection

Ready for customization to your use case.
