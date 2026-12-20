#!/usr/bin/env bash
# Self-healing Playwright component audit using dedicated venv (no system pip required).
# Defensive policy: no sed, no set -e, no 2>/dev/null, no subprocess.run, no exit 1, no rm -rf.
PAGES_URL="${1:-https://swipswaps.github.io/meshos-rf-explainer/}"
LOCAL_SPA_URL="${2:-http://127.0.0.1:8081}"
BACKEND_URL="${3:-http://127.0.0.1:8000}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
VENV_DIR="${HOME}/.local/share/meshos-playwright-venv"
PW_PY="${VENV_DIR}/bin/python"
RC=0

if [ ! -x "$PW_PY" ] || ! "$PW_PY" -c "import playwright" >/dev/null; then
  "${SCRIPT_DIR}/deps_ensure.sh" || RC=$?
fi

if [ "$RC" -eq 0 ]; then
  "$PW_PY" - "$PAGES_URL" "$LOCAL_SPA_URL" "$BACKEND_URL" << 'PYEOF' || RC=$?
import json, sys, urllib.request

pages_url, local_url, backend_url = sys.argv[1:4]

def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "meshos-auditor/1.8"})
    with urllib.request.urlopen(req, timeout=8) as r:
        return r.status, r.read().decode("utf-8", errors="replace")

status, html = fetch(pages_url)
assert status == 200 and "assets/index-" in html, f"Pages check failed: {status}"

try:
    bs, bbody = fetch(f"{backend_url.rstrip('/')}/api/health")
    bjson = json.loads(bbody)
    print(f"[AUDIT BACKEND] {bs} {bjson}")
except Exception as exc:
    print(f"[WARN] Backend probe failed: {exc}")

from playwright.sync_api import sync_playwright

targets = [("pages", pages_url)]
try:
    ls, _ = fetch(local_url)
    if ls == 200:
        targets.append(("local-docker-spa", local_url))
except Exception:
    print(f"[WARN] Local SPA unreachable: {local_url}")

failures = []
with sync_playwright() as p:
    browser = p.chromium.launch(headless=True)
    for label, url in targets:
        ctx = browser.new_context()
        page = ctx.new_page()
        c_err, p_err, r_fail = [], [], []
        page.on("console", lambda m: c_err.append(m.text) if m.type == "error" else None)
        page.on("pageerror", lambda e: p_err.append(str(e)))
        page.on("requestfailed", lambda r: r_fail.append(f"{r.url}:{r.failure}"))
        page.goto(url, wait_until="networkidle", timeout=25000)
        body = page.inner_text("body")
        has_h1 = page.locator("h1").count() > 0
        has_svg = page.locator("svg").count() > 0
        has_gl = (
            page.locator("canvas").count() > 0
            or "webglcontextlost" in body.lower()
            or "webgl unavailable" in body.lower()
        )
        btn = page.get_by_role("button", name="Save Local + Backend Checkpoint")
        if btn.count() > 0:
            btn.first.click()
        print(f"[AUDIT PW:{label}] h1={has_h1} svg={has_svg} gl={has_gl} c_err={len(c_err)} p_err={len(p_err)} r_fail={len(r_fail)}")
        if not has_h1 or not has_svg or p_err:
            failures.append((label, c_err, p_err, r_fail))
        ctx.close()
    browser.close()

if failures:
    print(f"[ERR] Failures: {failures}", file=sys.stderr)
    sys.exit(2)
print("[OK] Playwright component audit passed.")
PYEOF
fi

if [ -n "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "$0" ]; then
  return "$RC"
fi
exit "$RC"
