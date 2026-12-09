#!/usr/bin/env bash
set -euo pipefail

# 1. Current user and effective UID
echo "User: $(id -un) (effective UID: $(id -u))"

# 2. Hostname and kernel release
echo "Hostname: $(hostname)"
echo "Kernel: $(uname -r)"

# 3. System date in ISO-8601 format
echo "Date: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"

# 4. Disk usage in human-readable form
echo "Disk usage:"
df -h /

# 5. Memory usage
echo "Memory usage:"
free -h

# 6. Docker daemon status
if docker info >/dev/null 2>&1; then
  echo "Docker daemon: running"
else
  echo "Docker daemon: not running"
fi
