#!/usr/bin/env bash
# Defensive policy: no sed, no set -e, no 2>/dev/null, no exit 1, no rm -rf.
BASE_URL="${1:-http://127.0.0.1:8000}"
curl -fsS "${BASE_URL}/api/health"
curl -fsS -X POST -H "Content-Type: application/json" \
  -d '{"title":"Smoke","body":"meshtastic E22","protocol":"meshtastic","vector":[0.1,0.8,0.3]}' \
  "${BASE_URL}/api/notes"
curl -fsS "${BASE_URL}/api/search?q=meshtastic"
curl -fsS -X POST -H "Content-Type: application/json" \
  -d '{"vector":[0.1,0.8,0.3],"limit":5}' \
  "${BASE_URL}/api/vector-search"
if [ -n "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "$0" ]; then
  return 0
fi
exit 0
