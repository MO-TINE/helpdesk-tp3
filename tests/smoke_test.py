"""Test de fumée exécuté par CodeBuild : l'application démarre et répond.

Utilise une base SQLite en mémoire : aucun accès à RDS ni aux secrets.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
os.environ.setdefault("DATABASE_URL", "sqlite:///:memory:")

from app import create_app, db  # noqa: E402
from app import models  # noqa: E402,F401

app = create_app()
with app.app_context():
    db.create_all()

client = app.test_client()

r = client.get("/health")
assert r.status_code == 200, f"/health -> {r.status_code}"
assert r.get_json()["status"] == "ok"

r = client.get("/ready")
assert r.status_code == 200, f"/ready -> {r.status_code}"

r = client.post("/tickets", data={
    "requester": "Test CodeBuild",
    "email": "test@example.com",
    "subject": "Build",
    "description": "Ticket de test CodeBuild",
})
assert r.status_code == 302, f"POST /tickets -> {r.status_code}"

r = client.get("/")
assert r.status_code == 200 and b"Ticket de test CodeBuild" in r.data

print("Smoke test OK : /health, /ready, creation et affichage d'un ticket")
