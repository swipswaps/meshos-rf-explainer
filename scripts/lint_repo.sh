#!/usr/bin/env bash
ROOT="${1:-.}"
RC=0
for shf in \
  "${ROOT}/scripts/backup_db.sh" \
  "${ROOT}/scripts/bootstrap_gh_pages.sh" \
  "${ROOT}/scripts/smoke_check.sh" \
  "${ROOT}/scripts/verify_assertions.sh" \
  "${ROOT}/scripts/lint_repo.sh"
do
  if [ -e "$shf" ]; then
    bash -n "$shf" || RC=2
  fi
done
if [ -e "${ROOT}/frontend/package.json" ]; then
  python3 -m json.tool "${ROOT}/frontend/package.json" >/dev/null || RC=2
fi
if [ -e "${ROOT}/backend/main.py" ]; then
  python3 -m py_compile "${ROOT}/backend/main.py" || RC=2
fi
if [ "$RC" -eq 0 ]; then
  printf '[OK] Shell, JSON, and Python syntax lint passed.\n'
fi
if [ -n "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "$0" ]; then
  return "$RC"
fi
exit "$RC"
