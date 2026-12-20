#!/usr/bin/env bash
# Provision, start, and detect Docker Compose backend + SPA planes.
# Defensive policy: no sed, no set -e, no 2>/dev/null, no subprocess.run, no exit 1, no rm -rf.
BACKEND_URL="${1:-http://127.0.0.1:8000}"
SPA_URL="${2:-http://127.0.0.1:8081}"
RETRIES="${3:-20}"
SLEEP_SEC="${4:-2}"
RC=0

if ! command -v docker >/dev/null; then
  printf '[ERR] docker CLI missing\n' >&2
  RC=2
elif ! docker info >/dev/null; then
  printf '[ERR] docker daemon unreachable\n' >&2
  RC=3
else
  if [ -f "frontend/package.json" ] && command -v npm >/dev/null; then
    if [ ! -d "frontend/node_modules" ]; then
      npm --prefix frontend install --no-audit --no-fund || RC=2
    fi
    if [ "$RC" -eq 0 ]; then
      npm --prefix frontend run build || RC=2
    fi
  fi

  if [ "$RC" -eq 0 ]; then
    docker compose pull --ignore-pull-failures || true
    docker compose up --build -d || RC=2
  fi

  if [ "$RC" -eq 0 ]; then
    i=1
    READY=0
    while [ "$i" -le "$RETRIES" ]; do
      HEALTH_JSON="$(curl -fsS "${BACKEND_URL}/api/health" || true)"
      SPA_CODE="$(curl -s -o /dev/null -w '%{http_code}' -L "${SPA_URL}/" || true)"
      if printf '%s' "$HEALTH_JSON" | grep -q '"status":"ok"' && [ "$SPA_CODE" = "200" ]; then
        printf '[DETECTED] backend=%s spa=%s health=%s\n' "$BACKEND_URL" "$SPA_URL" "$HEALTH_JSON"
        READY=1
        break
      fi
      printf '[WAIT %s/%s] backend_ok=%s spa_http=%s\n' "$i" "$RETRIES" "$(test -n "$HEALTH_JSON" && echo yes || echo no)" "${SPA_CODE:-000}"
      sleep "$SLEEP_SEC"
      i=$((i + 1))
    done
    if [ "$READY" -ne 1 ]; then
      docker compose ps || true
      docker compose logs --tail=40 || true
      RC=3
    fi
  fi
fi

if [ -n "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "$0" ]; then
  return "$RC"
fi
exit "$RC"
