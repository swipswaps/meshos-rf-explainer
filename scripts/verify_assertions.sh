#!/usr/bin/env bash
ROOT="${1:-.}"
RC=0
for f in \
  ".gitignore" \
  "README.txt" \
  "requirements.txt" \
  "docker-compose.yml" \
  "backend/Dockerfile" \
  "backend/main.py" \
  "backend/tests/test_api.py" \
  "nginx/nginx.conf" \
  "frontend/package.json" \
  "frontend/index.html" \
  "frontend/vite.config.js" \
  "frontend/src/main.jsx" \
  "frontend/src/WaterfallViz.jsx" \
  ".github/workflows/pages.yml" \
  "scripts/backup_db.sh" \
  "scripts/bootstrap_gh_pages.sh" \
  "scripts/smoke_check.sh" \
  "scripts/lint_repo.sh"
do
  if [ ! -s "${ROOT}/${f}" ]; then
    printf '[ERR] Missing or empty: %s\n' "$f" >&2
    RC=2
  fi
done
if grep -q '@types/react-dom.*\^18\.3\.12' "${ROOT}/frontend/package.json"; then
  printf '[ERR] Unresolvable @types/react-dom range in frontend/package.json\n' >&2
  RC=2
fi
if [ "$RC" -eq 0 ]; then
  printf '[OK] All repository assertions passed.\n'
fi
if [ -n "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "$0" ]; then
  return "$RC"
fi
exit "$RC"
