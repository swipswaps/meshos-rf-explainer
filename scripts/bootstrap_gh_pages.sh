#!/usr/bin/env bash
# Idempotent git init/commit + gh repo create + gh api Pages provision + bounded monitor + xdg-open.
# Defensive policy: no sed, no set -e, no 2>/dev/null, no exit 1, no rm -rf.
OWNER="${1:-swipswaps}"
REPO="${2:-meshos-rf-explainer}"
POLL_SEC="${3:-10}"
POLL_LIMIT="${4:-18}"
RC=0
PAGES_URL=""

if ! command -v gh; then
  printf '[ERR] gh CLI not installed\n' >&2
  RC=2
else
  if [ ! -d .git ]; then
    git init -b main
    git add .
    git commit -m "chore: bootstrap meshos-rf-explainer" || true
  fi

  if ! gh api "repos/${OWNER}/${REPO}"; then
    gh repo create "${OWNER}/${REPO}" --public --source=. --remote=origin --push || \
      gh api --method POST /user/repos -f name="$REPO" -f private=false
  else
    git remote get-url origin || git remote add origin "https://github.com/${OWNER}/${REPO}.git"
    git push -u origin main || true
  fi

  gh api --method PUT "repos/${OWNER}/${REPO}/pages" -f build_type=workflow || \
    gh api --method POST "repos/${OWNER}/${REPO}/pages" -f build_type=workflow || \
    printf '[WARN] Pages API returned non-zero (may already be provisioned)\n' >&2

  i=1
  while [ "$i" -le "$POLL_LIMIT" ]; do
    PAGES_URL="$(gh api "repos/${OWNER}/${REPO}/pages" --jq '.html_url' || true)"
    RUN_INFO="$(gh api "repos/${OWNER}/${REPO}/actions/runs?per_page=1" --jq '.workflow_runs[0] | "\(.status):\(.conclusion)"' || true)"
    printf '[MON %s/%s] pages=%s run=%s\n' "$i" "$POLL_LIMIT" "${PAGES_URL:-pending}" "${RUN_INFO:-none}"
    if [ -n "$PAGES_URL" ] && printf '%s' "$RUN_INFO" | grep -q 'completed:success'; then
      break
    fi
    sleep "$POLL_SEC"
    i=$((i + 1))
  done

  if [ -z "$PAGES_URL" ]; then
    PAGES_URL="https://${OWNER}.github.io/${REPO}/"
  fi
  printf '[OK] Explainer URL: %s\n' "$PAGES_URL"

  if command -v xdg-open && [ -n "${DISPLAY:-}" ]; then
    xdg-open "$PAGES_URL" &
  fi
fi

if [ -n "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "$0" ]; then
  return "$RC"
fi
exit "$RC"
