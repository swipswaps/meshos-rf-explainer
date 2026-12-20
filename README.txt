how we got here
http://www.youtube.com/watch?v=hAV9Z34LvO0
https://developer.mozilla.org/en-US/docs/Web/Security/Defenses/Mixed_content
https://developer.mozilla.org/en-US/docs/Web/Security/Defenses/Secure_Contexts
https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/CORS/Errors
https://docs.datasette.io/en/latest/changelog.html
ISBN 978-0132126953, ISBN 978-0470631553, ISBN 978-1449373320

where we are
Dual-plane MeshOS RF Audit Explainer with FastAPI/SQLite WAL+FTS5 Docker backend, Vite/React/Three.js/D3 frontend,
fail-closed GitHub Pages monitor, Playwright component auditor, and xdg-open launcher.

how to use
1. ./scripts/verify_assertions.sh . && ./scripts/lint_repo.sh .
2. ./scripts/docker_up_detect.sh http://127.0.0.1:8000 http://127.0.0.1:8081
3. ./scripts/bootstrap_gh_pages.sh swipswaps meshos-rf-explainer 10 24
4. ./scripts/playwright_audit.sh https://swipswaps.github.io/meshos-rf-explainer/ http://127.0.0.1:8081 http://127.0.0.1:8000
