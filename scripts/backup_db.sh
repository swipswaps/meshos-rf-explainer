#!/usr/bin/env bash
# Defensive policy: no sed, no set -e, no 2>/dev/null, no exit 1, no rm -rf.
# Ref: ISBN 978-1449373320
DB_FILE="${1:-./data/mesh_audit.db}"
OUT_DIR="${2:-./backups}"
STAMP="$(date +%Y%m%d_%H%M%S)"
RC=0

if [ ! -f "$DB_FILE" ]; then
  printf '[ERR] Database not found: %s\n' "$DB_FILE" >&2
  RC=2
else
  mkdir -p "$OUT_DIR"
  DEST="${OUT_DIR}/mesh_audit_${STAMP}.db"
  if command -v sqlite3; then
    sqlite3 "$DB_FILE" "PRAGMA wal_checkpoint(TRUNCATE);"
    python3 - "$DB_FILE" "$DEST" << 'PYEOF'
import sqlite3, sys
src = sqlite3.connect(sys.argv[1])
dst = sqlite3.connect(sys.argv[2])
src.backup(dst)
dst.close()
src.close()
PYEOF
  else
    cp -p "$DB_FILE" "$DEST"
  fi
  test -s "$DEST"
  printf '[OK] Backup written: %s\n' "$DEST"
fi

if [ -n "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "$0" ]; then
  return "$RC"
fi
exit "$RC"
