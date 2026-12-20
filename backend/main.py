"""
Citations:
  https://docs.datasette.io/en/latest/changelog.html
  https://shaharia.com/blog/choosing-embeddable-vector-database-go-application/
  ISBN 978-1449373320
Verbatim primary source quotes (http://www.youtube.com/watch?v=hAV9Z34LvO0):
  "it allows you to run multiple mesh apps on one device so you can see here you've got Mesh OS Meshcore Mesh OS Chat Meshtastic Reticulum"
  "all of these apps they basically just sense which um which chip you've actually put on"
"""
import json
import math
import os
import sqlite3
from pathlib import Path
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

DB_PATH = Path(os.environ.get("MESH_DB_PATH", "/data/mesh_audit.db"))
DB_PATH.parent.mkdir(parents=True, exist_ok=True)

app = FastAPI(title="MeshOS RF Audit Backend", version="1.5.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


class AuditNoteIn(BaseModel):
    title: str
    body: str
    protocol: str = "meshtastic"
    vector: list[float] = []


class VectorQueryIn(BaseModel):
    vector: list[float]
    limit: int = 10


def open_db() -> tuple[sqlite3.Connection, bool, str]:
    conn = sqlite3.connect(str(DB_PATH), check_same_thread=False)
    conn.execute("PRAGMA journal_mode=WAL;")
    conn.execute("PRAGMA synchronous=NORMAL;")
    conn.execute(
        "CREATE TABLE IF NOT EXISTS notes ("
        "id INTEGER PRIMARY KEY AUTOINCREMENT, "
        "title TEXT NOT NULL, "
        "body TEXT NOT NULL, "
        "protocol TEXT NOT NULL, "
        "vector_json TEXT NOT NULL DEFAULT '[]')"
    )
    conn.execute(
        "CREATE VIRTUAL TABLE IF NOT EXISTS notes_fts USING fts5(title, body, protocol);"
    )
    vec_loaded = False
    vec_status = "disabled"
    try:
        import sqlite_vec  # type: ignore

        conn.enable_load_extension(True)
        sqlite_vec.load(conn)
        conn.enable_load_extension(False)
        vec_loaded = True
        vec_status = "sqlite-vec-loaded"
    except Exception as exc:
        vec_status = f"fallback-python-cosine:{type(exc).__name__}"
    return conn, vec_loaded, vec_status


def cosine_sim(a: list[float], b: list[float]) -> float:
    if not a or not b or len(a) != len(b):
        return 0.0
    dot = sum(x * y for x, y in zip(a, b))
    na = math.sqrt(sum(x * x for x in a))
    nb = math.sqrt(sum(y * y for y in b))
    return dot / (na * nb) if na and nb else 0.0


@app.get("/api/health")
def health() -> dict:
    conn, vec_loaded, vec_status = open_db()
    try:
        journal = conn.execute("PRAGMA journal_mode;").fetchone()[0]
        count = conn.execute("SELECT COUNT(*) FROM notes;").fetchone()[0]
        return {
            "status": "ok",
            "db_path": str(DB_PATH),
            "journal_mode": journal,
            "notes_count": count,
            "vector_extension_loaded": vec_loaded,
            "vector_mode": vec_status,
        }
    finally:
        conn.close()


@app.post("/api/notes")
def create_note(note: AuditNoteIn) -> dict:
    conn, vec_loaded, vec_status = open_db()
    try:
        cur = conn.execute(
            "INSERT INTO notes(title, body, protocol, vector_json) VALUES (?, ?, ?, ?);",
            (note.title, note.body, note.protocol, json.dumps(note.vector)),
        )
        note_id = cur.lastrowid
        conn.execute(
            "INSERT INTO notes_fts(rowid, title, body, protocol) VALUES (?, ?, ?, ?);",
            (note_id, note.title, note.body, note.protocol),
        )
        conn.commit()
        return {"id": note_id, "vector_mode": vec_status, "vector_extension_loaded": vec_loaded}
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


@app.get("/api/search")
def search_notes(q: str = "") -> dict:
    conn, vec_loaded, vec_status = open_db()
    try:
        if q.strip():
            rows = conn.execute(
                "SELECT rowid, title, body, protocol FROM notes_fts WHERE notes_fts MATCH ? LIMIT 25;",
                (q,),
            ).fetchall()
        else:
            rows = conn.execute(
                "SELECT id, title, body, protocol FROM notes ORDER BY id DESC LIMIT 25;"
            ).fetchall()
        return {
            "query": q,
            "vector_mode": vec_status,
            "vector_extension_loaded": vec_loaded,
            "results": [
                {"id": r[0], "title": r[1], "body": r[2], "protocol": r[3]} for r in rows
            ],
        }
    finally:
        conn.close()


@app.post("/api/vector-search")
def vector_search(req: VectorQueryIn) -> dict:
    conn, vec_loaded, vec_status = open_db()
    try:
        rows = conn.execute("SELECT id, title, protocol, vector_json FROM notes;").fetchall()
        scored = []
        for row_id, title, protocol, vec_raw in rows:
            try:
                vec = json.loads(vec_raw)
            except Exception:
                vec = []
            scored.append({"id": row_id, "title": title, "protocol": protocol, "score": cosine_sim(req.vector, vec)})
        scored.sort(key=lambda item: item["score"], reverse=True)
        return {
            "vector_mode": vec_status,
            "vector_extension_loaded": vec_loaded,
            "results": scored[: max(1, min(req.limit, 50))],
        }
    finally:
        conn.close()
