#!/usr/bin/env bash
# Defensive policy: no sed, no set -e, no 2>/dev/null, no subprocess.run, no exit 1, no rm -rf.
OWNER="${1:-swipswaps}"
REPO="${2:-meshos-rf-explainer}"
POLL_SEC="${3:-10}"
POLL_LIMIT="${4:-24}"
RC=0
DEPLOYED=0
PAGES_URL=""

if ! command -v gh >/dev/null; then
  printf '[ERR] gh CLI not installed\n' >&2
  RC=2
else
  if [ ! -d .git ]; then
    git init -b main
  fi
  git config user.name >/dev/null || git config user.name "swipswaps"
  git config user.email >/dev/null || git config user.email "swipswaps@users.noreply.github.com"
  git add .
  git commit -m "fix(pages): fail-closed monitor and live HTTP gate" || true

  if ! gh repo view "${OWNER}/${REPO}" --json name >/dev/null; then
    gh repo create "${OWNER}/${REPO}" --public --source=. --remote=origin --push
  else
    git remote get-url origin >/dev/null || git remote add origin "https://github.com/${OWNER}/${REPO}.git"
    git push -u origin main
  fi

  HEAD_SHA="$(git rev-parse HEAD)"

  if ! gh api --silent "repos/${OWNER}/${REPO}/pages"; then
    gh api --silent --method POST "repos/${OWNER}/${REPO}/pages" -f build_type=workflow
  else
    gh api --silent --method PUT "repos/${OWNER}/${REPO}/pages" -f build_type=workflow || true
  fi

  i=1
  RUN_ID=""
  RUN_STATUS=""
  RUN_CONCLUSION=""
  while [ "$i" -le "$POLL_LIMIT" ]; do
    PAGES_URL="$(gh api "repos/${OWNER}/${REPO}/pages" --jq '.html_url // empty' || true)"
    RUN_ROW="$(gh run list --repo "${OWNER}/${REPO}" --workflow "pages.yml" --limit 5 --json databaseId,headSha,status,conclusion --jq ".[] | select(.headSha == \"${HEAD_SHA}\") | \"\(.databaseId):\(.status):\(.conclusion)\"" | head -n 1 || true)"
    if [ -z "$RUN_ROW" ]; then
      RUN_ROW="$(gh run list --repo "${OWNER}/${REPO}" --workflow "pages.yml" --limit 1 --json databaseId,status,conclusion --jq '.[0] | "\(.databaseId):\(.status):\(.conclusion)"' || true)"
    fi
    RUN_ID="$(printf '%s' "$RUN_ROW" | cut -d: -f1)"
    RUN_STATUS="$(printf '%s' "$RUN_ROW" | cut -d: -f2)"
    RUN_CONCLUSION="$(printf '%s' "$RUN_ROW" | cut -d: -f3)"
    printf '[MON %s/%s] sha=%s run=%s pages=%s\n' "$i" "$POLL_LIMIT" "${HEAD_SHA:0:7}" "${RUN_ROW:-pending}" "${PAGES_URL:-pending}"

    if [ "$RUN_STATUS" = "completed" ] && [ "$RUN_CONCLUSION" = "failure" ]; then
      printf '[ERR] Pages workflow failed (run_id=%s)\n' "$RUN_ID" >&2
      gh run view "$RUN_ID" --repo "${OWNER}/${REPO}" --log-failed || true
      RC=2
      break
    fi

    if [ "$RUN_STATUS" = "completed" ] && [ "$RUN_CONCLUSION" = "success" ] && [ -n "$PAGES_URL" ]; then
      HTTP_CODE="$(curl -s -o /dev/null -w '%{http_code}' -L "$PAGES_URL" || true)"
      printf '[PROBE] %s -> HTTP %s\n' "$PAGES_URL" "${HTTP_CODE:-000}"
      if [ "$HTTP_CODE" = "200" ]; then
        DEPLOYED=1
        break
      fi
    fi

    sleep "$POLL_SEC"
    i=$((i + 1))
  done

  if [ "$DEPLOYED" -eq 1 ]; then
    printf '[OK] Live Explainer URL: %s\n' "$PAGES_URL"
    if command -v xdg-open >/dev/null && [ -n "${DISPLAY:-}" ]; then
      xdg-open "$PAGES_URL" &
    fi
  else
    if [ "$RC" -eq 0 ]; then
      printf '[ERR] Timed out after %s polls (%ss budget) without HTTP 200\n' "$POLL_LIMIT" "$((POLL_LIMIT * POLL_SEC))" >&2
      RC=3
    fi
  fi
fi

if [ -n "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "$0" ]; then
  return "$RC"
fi
exit "$RC"
