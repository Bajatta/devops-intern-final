#!/usr/bin/env bash
set -euo pipefail

# Target URL is the first argument, defaulting to localhost:8080
URL="${1:-http://localhost:8080}"

# Ask for the HTTP status code only, with a 5 second limit
status="$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$URL" || true)"

if [ "$status" = "200" ]; then
  echo "OK: $URL returned HTTP 200"
  exit 0
fi

echo "FAIL: $URL returned HTTP ${status:-none} (expected 200)" >&2
exit 1
