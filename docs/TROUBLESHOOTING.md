# Troubleshooting Guide

This guide covers common issues and their solutions when running the ORAS PoC.

## macOS Port 5000 Conflict (AirPlay Receiver)

### Symptom

Registry fails to start with error:
```
[ERROR] Registry failed to start within 30 seconds
```

When testing connectivity:
```bash
curl http://localhost:5000/v2/
# Returns: HTTP/1.1 403 Forbidden
# Server: AirTunes/925.5.1
```

### Root Cause

macOS uses port 5000 for AirPlay Receiver (ControlCenter/AirTunes), which conflicts with the Zot registry.

### Solution Options

#### Option 1: Disable AirPlay Receiver (Recommended)

1. Open **System Settings** (or **System Preferences** on older macOS)
2. Go to **General** → **AirDrop & Handoff** (or **Sharing**)
3. Disable **AirPlay Receiver**

After disabling:
```bash
# Stop any existing registry
./scripts/setup/stop-registry.sh

# Start registry again
./scripts/setup/start-registry.sh

# Verify it works
curl http://localhost:5000/v2/
# Should return: {} (empty JSON, not 403)
```

#### Option 2: Change Registry Port

If you need to keep AirPlay enabled, change the registry port to 5001:

**1. Update `scripts/setup/start-registry.sh`:**
```bash
REGISTRY_PORT="5001"  # Change from 5000 to 5001
```

**2. Update `config/artifact-config.json`:**
```json
{
  "registry": {
    "url": "localhost:5001",
    "plain_http": true
  },
  ...
}
```

**3. Update `config/consumer-config.json` (if it has registry URL):**
```json
{
  "registry_url": "localhost:5001",
  ...
}
```

**4. Restart registry:**
```bash
./scripts/setup/stop-registry.sh
./scripts/setup/start-registry.sh
```

**5. Verify:**
```bash
curl http://localhost:5001/v2/
# Should return: {}
```

### Verification

After applying either solution, verify the registry is accessible:

```bash
# Check if registry responds
curl -s http://localhost:5000/v2/ | python3 -m json.tool
# Expected: {}

# Or if using port 5001
curl -s http://localhost:5001/v2/ | python3 -m json.tool
# Expected: {}
```

## Other Common Issues

### Docker Not Running

**Symptom:**
```
[ERROR] Docker not found or not running
```

**Solution:**
- Start Docker Desktop (macOS/Windows)
- Or start Docker Engine (Linux): `sudo systemctl start docker`

### ORAS Binary Not Found

**Symptom:**
```
[ERROR] ORAS not installed
```

**Solution:**
```bash
./scripts/setup/install-oras.sh
```

### Daemon Won't Start

**Symptom:**
```
[ERROR] Daemon is already running
```

**Solution:**
```bash
# Stop existing daemon
./scripts/consumer/daemon.sh stop

# Start fresh
./scripts/consumer/daemon.sh start
```

### Daemon Not Detecting Versions

**Symptom:**
- Versions are published but not pulled
- Daemon logs show no activity

**Solution:**

1. **Check daemon is running:**
   ```bash
   ./scripts/consumer/daemon.sh status
   ```

2. **Check daemon logs:**
   ```bash
   tail -f ./data/consumer/logs/daemon.log
   ```

3. **Verify registry connectivity:**
   ```bash
   curl http://localhost:5000/v2/
   ```

4. **Check poll interval** in `config/consumer-config.json`:
   ```json
   {
     "monitoring": {
       "poll_interval_seconds": 30  // Daemon checks every 30s
     }
   }
   ```

5. **Verify version was published:**
   ```bash
   ./bin/oras repo tags localhost:5000/poc/content --plain-http
   ```

### Permission Denied Errors

**Symptom:**
```
Permission denied: ./scripts/consumer/daemon.sh
```

**Solution:**
```bash
chmod +x ./scripts/**/*.sh
```

### Python3 Not Found

**Symptom:**
```
[ERROR] python3 not found
```

**Solution:**
- macOS: Python3 is usually pre-installed. Try `python3 --version`
- Install via Homebrew: `brew install python3`
- Linux: `sudo apt-get install python3` (Debian/Ubuntu) or `sudo yum install python3` (RHEL/CentOS)

### Clean Start

If you encounter persistent issues, do a complete clean restart:

```bash
# Stop everything
./scripts/consumer/daemon.sh stop
./scripts/setup/stop-registry.sh --clean

# Clean all data
rm -rf ./data/consumer/artifacts/*
rm -f ./data/consumer/state/last-version.txt
rm -f ./data/consumer/logs/daemon.log
rm -rf ./data/producer/staging/*
rm -rf ./data/registry/*

# Start fresh
./scripts/setup/start-registry.sh
./scripts/setup/verify-setup.sh
```

## Getting Help

If you continue to experience issues:

1. **Check logs:**
   - Daemon: `cat ./data/consumer/logs/daemon.log`
   - Registry: `docker logs oras-poc-registry`

2. **Verify setup:**
   ```bash
   ./scripts/setup/verify-setup.sh
   ```

3. **Run diagnostic:**
   ```bash
   echo "=== Docker Status ==="
   docker ps | grep oras-poc-registry

   echo "=== ORAS Version ==="
   ./bin/oras version

   echo "=== Registry Connectivity ==="
   curl -v http://localhost:5000/v2/

   echo "=== Port 5000 Usage ==="
   lsof -i :5000
   ```

4. **Report issue** with diagnostic output

## Known Limitations

- **macOS ARM64**: Zot registry image is linux/amd64, runs via Rosetta emulation (slight performance impact)
- **Port 5000**: Conflicts with macOS AirPlay - disable AirPlay or change port
- **Poll Interval**: 30-second delay before daemon detects new versions
- **Plain HTTP**: Registry uses HTTP not HTTPS (for PoC/local development only)

## Best Practices

1. **Always verify setup** before running tests:
   ```bash
   ./scripts/setup/verify-setup.sh
   ```

2. **Check daemon status** regularly:
   ```bash
   ./scripts/consumer/daemon.sh status
   ```

3. **Monitor logs** during development:
   ```bash
   tail -f ./data/consumer/logs/daemon.log
   ```

4. **Clean between major changes:**
   ```bash
   make clean
   make setup
   ```

5. **Use Make commands** for consistency:
   ```bash
   make help  # See all available commands
   ```
