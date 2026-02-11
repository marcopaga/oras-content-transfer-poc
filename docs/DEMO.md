# Continuous Demo Guide

This guide explains how to run the interactive continuous content transfer demonstration.

## Overview

The continuous demo (`tests/continuous-demo.sh`) provides a real-time, visual demonstration of the complete ORAS-based JSON content transfer workflow. It shows:

- **Continuous monitoring** with a running daemon
- **Auto-detection** of new versions as they're published
- **Auto-pulling** of content without manual intervention
- **Live log streaming** showing daemon activity in real-time
- **Content verification** with JSON previews
- **Complete data flow** from producer to consumer

## Quick Start

### Option 1: Using Make (Recommended)

```bash
make demo
```

### Option 2: Direct Execution

```bash
./tests/continuous-demo.sh
```

## What the Demo Does

The demo runs through 6 phases automatically:

### Phase 1: Initialize Environment
- Checks prerequisites (Docker, Python3, ORAS, Registry)
- Cleans any previous test data
- Creates required directories
- Verifies all components are ready

### Phase 2: Start Continuous Monitoring Daemon
- Starts the daemon in background
- Begins monitoring for version updates
- Starts live log display showing daemon activity

### Phase 3: Publish Version 1.0.0
- Creates and publishes initial version (v1.0.0)
- Waits for daemon to detect (30-35 seconds)
- Verifies auto-pull succeeded
- Displays JSON content preview

### Phase 4: Publish Version 1.1.0
- Publishes minor update (v1.1.0) while daemon runs
- Daemon automatically detects new version
- Auto-pulls content without intervention
- Shows updated content preview

### Phase 5: Publish Version 2.0.0
- Publishes major update (v2.0.0)
- Daemon continues monitoring and detects update
- Auto-pulls latest version
- Displays final content preview

### Phase 6: Final Verification & Summary
- Stops daemon gracefully
- Verifies all versions were pulled correctly
- Checks state file accuracy
- Confirms registry tags exist
- Shows daemon log summary
- Displays comprehensive test results

## Demo Output

The demo provides color-coded, real-time output:

- **Green** - Success messages and confirmations
- **Blue** - Section headers and information
- **Cyan** - Step descriptions
- **Yellow** - Waiting/countdown indicators
- **Magenta** - Daemon log messages
- **Red** - Error messages (if any)

### Live Features

1. **Progress Indicators**: Visual spinners and countdowns during wait periods
2. **Live Daemon Logs**: Real-time streaming of daemon activity
3. **Content Previews**: Pretty-printed JSON showing first 15 lines
4. **Verification Checks**: Automated validation at each step

## Duration

Total demo time: **~3 minutes**

- Setup: ~30 seconds
- v1.0.0: ~40 seconds
- v1.1.0: ~40 seconds
- v2.0.0: ~40 seconds
- Verification: ~20 seconds

Most time is spent waiting for the daemon's 30-second poll interval to detect new versions.

## Prerequisites

The demo checks for and sets up:

- ✅ **Docker** - For running the Zot registry
- ✅ **Python3** - For JSON validation and parsing
- ✅ **ORAS CLI** - Automatically installed if missing
- ✅ **Registry** - Automatically started if not running

## What You'll See

### During Execution

```
================================================================
ORAS PoC - Continuous Content Transfer Demo
================================================================

┌──────────────────────────────────────────────────────────────┐
│ Phase 1: Initialize Environment
└──────────────────────────────────────────────────────────────┘

[STEP] Cleaning previous test data...
[✓] Environment initialized

┌──────────────────────────────────────────────────────────────┐
│ Phase 2: Start Continuous Monitoring Daemon
└──────────────────────────────────────────────────────────────┘

[DAEMON] Daemon started (PID: 12345)
[DAEMON] Poll interval: 30s, Auto-pull: true
[DAEMON] Checking for updates...

...and so on
```

### Final Summary

```
================================================================
DEMONSTRATION COMPLETE ✓
================================================================

Summary of Continuous Workflow:

✓ Infrastructure Setup
  • ORAS CLI installed and configured
  • Zot registry running on localhost:5000

✓ Producer Operations
  • Published v1.0.0 (initial release)
  • Published v1.1.0 (minor update)
  • Published v2.0.0 (major update)
  • All versions tagged and stored in registry

✓ Consumer Operations
  • Daemon started for continuous monitoring
  • All versions auto-detected within 30-35 seconds
  • All versions auto-pulled successfully
  • Version state tracked correctly

✓ Data Verification
  • All JSON content valid and readable
  • State file shows latest version (v2.0.0)
  • No errors in daemon logs

Test Statistics:
  • Versions published: 3 (v1.0.0, v1.1.0, v2.0.0)
  • Auto-detections: 3/3 successful
  • Auto-pulls: 3/3 successful
  • Success rate: 100%
```

## After the Demo

### Inspect Results

The demo preserves test data by default. You can inspect:

**Downloaded Artifacts**:
```bash
ls -la ./data/consumer/artifacts/
# Shows: v1.0.0/, v1.1.0/, v2.0.0/
```

**Read Content**:
```bash
# View v1.0.0 content
cat ./data/consumer/artifacts/v1.0.0/*.json | python3 -m json.tool

# View v1.1.0 content
cat ./data/consumer/artifacts/v1.1.0/*.json | python3 -m json.tool

# View v2.0.0 content
cat ./data/consumer/artifacts/v2.0.0/*.json | python3 -m json.tool
```

**Check State File**:
```bash
cat ./data/consumer/state/last-version.txt
# Shows: v2.0.0
```

**Review Daemon Logs**:
```bash
cat ./data/consumer/logs/daemon.log
# Shows complete daemon activity timeline
```

**List Registry Tags**:
```bash
./bin/oras repo tags localhost:5000/poc/content --plain-http
# Shows: latest, v1.0.0, v1.1.0, v2.0.0
```

### Cleanup

The demo asks at the end if you want to clean up test data:

- **Yes (y)**: Removes all test artifacts, logs, and state
- **No (N)**: Preserves data for inspection (default)

Manual cleanup anytime:
```bash
make clean
```

## Troubleshooting

### Demo Fails to Start

**Issue**: "Docker not found"
```bash
# Install Docker Desktop for macOS
# Or Docker Engine for Linux
```

**Issue**: "Registry not running"
```bash
make start-registry
```

**Issue**: "ORAS not installed"
```bash
make install
```

### Demo Hangs During Detection

**Issue**: Daemon not detecting versions
```bash
# Check daemon logs
tail -f ./data/consumer/logs/daemon.log

# Verify registry connectivity
docker ps | grep oras-poc-registry

# Check if version was published
./bin/oras repo tags localhost:5000/poc/content --plain-http
```

### Daemon Errors

**Issue**: Permission denied
```bash
# Ensure script is executable
chmod +x ./scripts/consumer/daemon.sh
```

**Issue**: Port conflicts
```bash
# Registry port 5000 may be in use
# Stop conflicting service or edit config/registry-config.json
```

## Comparison with E2E Test

| Feature | E2E Test (`make test`) | Continuous Demo (`make demo`) |
|---------|----------------------|----------------------------|
| **Purpose** | Automated testing | Interactive demonstration |
| **Duration** | ~2 minutes | ~3 minutes |
| **Output** | Minimal, test-focused | Verbose, visual, educational |
| **Live Logs** | No | Yes, real-time streaming |
| **Content Preview** | No | Yes, JSON previews |
| **Interactivity** | Fully automated | Interactive with prompts |
| **Use Case** | CI/CD, validation | Learning, demos, showcases |

## Use Cases

### For Developers
- **Understand the workflow** by watching it happen in real-time
- **Debug issues** with live daemon log streaming
- **Verify changes** after modifying scripts or configs

### For Demos
- **Show stakeholders** how the system works end-to-end
- **Present capabilities** with visual, color-coded output
- **Demonstrate reliability** with automated verification

### For Learning
- **See the timing** of detections and polls
- **Observe daemon behavior** through live logs
- **Understand data flow** with content previews

## Next Steps

After running the demo:

1. **Try manual operations**:
   ```bash
   make publish V=v3.0.0
   make daemon-start
   make daemon-status
   ```

2. **Experiment with configs**:
   - Edit `config/consumer-config.json` to change poll interval
   - Edit `config/producer-config.json` to customize metadata

3. **Run automated tests**:
   ```bash
   make test
   ```

4. **Read the documentation**:
   - [README.md](../README.md) - Project overview
   - [ARCHITECTURE.md](../docs/ARCHITECTURE.md) - System design
   - [TESTING.md](../docs/TESTING.md) - Testing guide

## Summary

The continuous demo provides a comprehensive, visual demonstration of the ORAS-based content transfer system in action. It's perfect for understanding how the system works, demonstrating capabilities, and verifying that everything is functioning correctly.

**Run it now**:
```bash
make demo
```

Happy demoing! 🚀
