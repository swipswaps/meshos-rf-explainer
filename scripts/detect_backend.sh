#!/usr/bin/env bash
# Provision, start, and detect Docker Compose backend + candidate endpoints.
# Defensive policy: no sed, no set -e, no 2>/dev/null, no subprocess.run, no exit 1, no rm -rf.
SPA_URL="${1:-http://127.0.0.1:8081}"
shift || true
CANDIDATES="${*:-http://127.0.0.1:8000 http://localhost:8000 http://10.100.0.25:8000}"
DOCKER_CMD="docker"
RC=0

if ! command -v docker >/dev/null; then
  printf '[ERR] docker CLI missing\n' >&2
  RC=2
else
  if ! docker info >/dev/null; then
    if command -v sudo >/dev/null && sudo -n docker info >/dev/null; then
      DOCKER_CMD="sudo docker"
    elif command -v sudo >/dev/null && sudo docker info >/dev/null; then
      DOCKER_CMD="sudo docker"
    else
      printf '[ERR] docker daemon unreachable\n' >&2
      RC=3
    fi
  fi
fi

if [ "$RC" -eq 0 ]; then
  if [ -f "frontend/package.json" ] && command -v npm >/dev/null; then
    if [ ! -d "frontend/node_modules" ]; then
      npm --prefix frontend install --no-audit --no-fund || RC=2
    fi
    if [ "$RC" -eq 0 ]; then
      npm --prefix frontend run build || RC=2
    fi
  fi
  if [ "$RC" -eq 0 ]; then
    $DOCKER_CMD compose up --build -d || RC=2
  fi
fi

DETECTED=""
if [ "$RC" -eq 0 ]; then
  i=1
  while [ "$i" -le 15 ]; do
    for base in $CANDIDATES; do
      HEALTH="$(curl -fsS --max-time 2 "${base%/}/api/health" || true)"
      if printf '%s' "$HEALTH" | grep -q '"status":"ok"'; then
        DETECTED="$base"
        printf '[DETECTED] backend=%s health=%s\n' "$base" "$HEALTH"
        break 2
      fi
    done
    sleep 2
    i=$((i + 1))
  done
  SPA_CODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 -L "${SPA_URL}/" || true)"
  printf '[DETECTED] spa=%s http=%s\n' "$SPA_URL" "${SPA_CODE:-000}"
  if [ -z "$DETECTED" ]; then
    $DOCKER_CMD compose ps || true
    RC=3
  fi
fi

if [ -n "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "$0" ]; then
  return "$RC"
fi
exit "$RC"
