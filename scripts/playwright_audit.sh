#!/usr/bin/env bash
# Audit every component on GitHub Pages and local Docker SPA/backend via Playwright.
# Defensive policy: no sed, no set -e, no 2>/dev/null, no subprocess.run, no exit 1, no rm -rf.
PAGES_URL="${1:-https://swipswaps.github.io/meshos-rf-explainer/}"
LOCAL_SPA_URL="${2:-http://127.0.0.1:8081}"
BACKEND_URL="${3:-http://127.0.0.1:8000}"
RC=0

python3 - "$PAGES_URL" "$LOCAL_SPA_URL" "$BACKEND_URL" << 'PYEOF' || RC=$?
import sys, urllib.request, json

pages_url, local_url, backend_url = sys.argv[1:4]

def check_http(url):
    req = urllib.request.Request(url, headers={"User-Agent": "meshos-auditor/1.6"})
    with urllib.request.urlopen(req, timeout=8) as resp:
        body = resp.read().decode("utf-8", errors="replace")
        return resp.status, body

status, html = check_http(pages_url)
assert status == 200, f"Pages HTTP {status}"
assert "assets/index-" in html, "Missing Vite module bundle in Pages HTML"
print(f"[AUDIT HTTP] pages={status} len={len(html)}")

try:
    h_status, h_body = check_http(f"{backend_url.rstrip('/')}/api/health")
    h_json = json.loads(h_body)
    assert h_status == 200 and h_json.get("status") == "ok"
    print(f"[AUDIT BACKEND] {backend_url}/api/health -> {h_json}")
except Exception as exc:
    print(f"[WARN] Backend not reachable during audit: {exc}")

try:
    from playwright.sync_api import sync_playwright
except Exception as exc:
    print(f"[ERR] Playwright Python package unavailable: {exc}", file=sys.stderr)
    sys.exit(2)

targets = [("pages", pages_url)]
try:
    s_status, _ = check_http(local_url)
    if s_status == 200:
        targets.append(("local-docker-spa", local_url))
except Exception:
    print(f"[WARN] Local SPA {local_url} not reachable; auditing Pages only")

failures = []
with sync_playwright() as p:
    browser = p.chromium.launch(headless=True)
    for label, url in targets:
        ctx = browser.new_context()
        page = ctx.new_page()
        console_errors = []
        page_errors = []
        failed_reqs = []
        page.on("console", lambda m: console_errors.append(m.text) if m.type == "error" else None)
        page.on("pageerror", lambda e: page_errors.append(str(e)))
        page.on("requestfailed", lambda r: failed_reqs.append(f"{r.url}:{r.failure}"))
        page.goto(url, wait_until="networkidle", timeout=25000)
        title = page.title()
        body_text = page.inner_text("body")
        has_h1 = page.locator("h1").count() > 0
        has_svg = page.locator("svg").count() > 0
        has_canvas_or_fallback = (
            page.locator("canvas").count() > 0
            or "webglcontextlost" in body_text.lower()
            or "webgl unavailable" in body_text.lower()
        )
        checkpoint_btn = page.get_by_role("button", name="Save Local + Backend Checkpoint")
        if checkpoint_btn.count() > 0:
            checkpoint_btn.first.click()
        print(
            f"[AUDIT PW:{label}] url={url} title={title!r} h1={has_h1} svg={has_svg} "
            f"gl_or_fallback={has_canvas_or_fallback} console_err={len(console_errors)} "
            f"page_err={len(page_errors)} req_fail={len(failed_reqs)}"
        )
        if not has_h1 or not has_svg or page_errors:
            failures.append((label, console_errors, page_errors, failed_reqs))
        ctx.close()
    browser.close()

if failures:
    print(f"[ERR] Playwright audit failures: {failures}", file=sys.stderr)
    sys.exit(2)
print("[OK] Playwright component audit passed.")
PYEOF

if [ -n "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "$0" ]; then
  return "$RC"
fi
exit "$RC"
