import os
import sys
import tempfile
from pathlib import Path
from fastapi.testclient import TestClient

REPO_ROOT = str(Path(__file__).resolve().parents[2])
if REPO_ROOT not in sys.path:
    sys.path.insert(0, REPO_ROOT)

with tempfile.NamedTemporaryFile(suffix=".db") as tmp:
    os.environ["MESH_DB_PATH"] = tmp.name
    from backend import main

    client = TestClient(main.app)
    health = client.get("/api/health")
    assert health.status_code == 200
    assert health.json()["journal_mode"] == "wal"

    created = client.post(
        "/api/notes",
        json={"title": "T1", "body": "reticulum sdr", "protocol": "reticulum", "vector": [1.0, 0.0]},
    )
    assert created.status_code == 200

    found = client.get("/api/search", params={"q": "reticulum"})
    assert found.status_code == 200
    assert len(found.json()["results"]) >= 1

    ranked = client.post("/api/vector-search", json={"vector": [1.0, 0.0], "limit": 3})
    assert ranked.status_code == 200
    assert ranked.json()["results"][0]["score"] >= 0.99
