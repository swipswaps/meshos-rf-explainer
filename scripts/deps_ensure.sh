#!/usr/bin/env bash
# Defensive policy: no sed, no set -e, no 2>/dev/null, no subprocess.run, no exit 1, no rm -rf.
RC=0
SUDO=""
if [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null; then
  SUDO="sudo"
fi

pkg_install() {
  if command -v dnf5 >/dev/null; then
    $SUDO dnf5 install -y --skip-unavailable "$@" || true
  elif command -v dnf >/dev/null; then
    $SUDO dnf install -y "$@" || true
  elif command -v apt-get >/dev/null; then
    $SUDO apt-get update && $SUDO apt-get install -y "$@" || true
  fi
}

if ! command -v docker >/dev/null || ! docker compose version >/dev/null; then
  pkg_install moby-engine docker-compose
fi

if command -v systemctl >/dev/null && command -v docker >/dev/null; then
  $SUDO systemctl enable --now docker || true
fi

if ! command -v node >/dev/null || ! command -v npm >/dev/null; then
  pkg_install nodejs npm
fi

VENV_DIR="${HOME}/.local/share/meshos-playwright-venv"
PW_PY="${VENV_DIR}/bin/python"
if [ ! -x "$PW_PY" ]; then
  python3 -m venv "$VENV_DIR" || {
    pkg_install python3-pip python3-virtualenv
    python3 -m venv "$VENV_DIR" || true
  }
fi

if [ -x "$PW_PY" ]; then
  if ! "$PW_PY" -c "import playwright" >/dev/null; then
    "$PW_PY" -m pip install --upgrade pip playwright || RC=2
  fi
  if [ "$RC" -eq 0 ] && [ ! -d "${HOME}/.cache/ms-playwright" ]; then
    "$PW_PY" -m playwright install chromium || true
  fi
  if command -v apt-get >/dev/null; then
    "$PW_PY" -m playwright install-deps chromium || true
  else
    pkg_install chromium nss atk cups-libs libdrm libxkbcommon libxcomposite libxdamage libxfixes libxrandr mesa-libgbm alsa-lib
  fi
else
  RC=2
fi

if [ -n "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "$0" ]; then
  return "$RC"
fi
exit "$RC"
