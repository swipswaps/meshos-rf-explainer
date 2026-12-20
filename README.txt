how we got here
http://www.youtube.com/watch?v=hAV9Z34LvO0
https://developer.mozilla.org/en-US/docs/Web/Security/Defenses/Mixed_content
https://developer.mozilla.org/en-US/docs/Web/Security/Defenses/Secure_Contexts
https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/CORS/Errors
https://docs.datasette.io/en/latest/changelog.html
https://shaharia.com/blog/choosing-embeddable-vector-database-go-application/
ISBN 978-0132126953, ISBN 978-0470631553, ISBN 978-1449373320

where we are
.gitignore, README.txt, requirements.txt, docker-compose.yml, backend/Dockerfile, backend/main.py,
backend/tests/test_api.py, nginx/nginx.conf, frontend/package.json, frontend/index.html,
frontend/vite.config.js, frontend/src/main.jsx, frontend/src/WaterfallViz.jsx,
.github/workflows/pages.yml, scripts/backup_db.sh, scripts/bootstrap_gh_pages.sh,
scripts/smoke_check.sh, scripts/verify_assertions.sh, scripts/lint_repo.sh

how to use
1. (cd frontend && npm install && npm run build)
2. docker compose up --build -d
3. ./scripts/smoke_check.sh http://127.0.0.1:8000
4. ./scripts/backup_db.sh ./data/mesh_audit.db ./backups
5. ./scripts/lint_repo.sh .
6. ./scripts/verify_assertions.sh .
7. ./scripts/bootstrap_gh_pages.sh swipswaps meshos-rf-explainer 10 18
