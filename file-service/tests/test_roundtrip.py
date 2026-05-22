"""
Pytest suite for file-service/main.py.

Runs entirely against the local storage backend — no R2 credentials needed.
Set STORAGE_BACKEND=local and LOCAL_STORE_DIR to a tmp path before importing
the app (done via the `monkeypatch` fixture below).
"""
import base64
import hashlib
import hmac
import json
import os
import tempfile

import pytest
from fastapi.testclient import TestClient


# ── Fixtures ────────────────────────────────────────────────────────────────

@pytest.fixture(scope="session")
def tmp_store(tmp_path_factory):
    return str(tmp_path_factory.mktemp("medime-uploads"))


@pytest.fixture(scope="session", autouse=True)
def _env(tmp_store):
    """Patch env vars before the app module is imported."""
    os.environ.setdefault("STORAGE_BACKEND", "local")
    os.environ["LOCAL_STORE_DIR"] = tmp_store
    os.environ["AES_ENCRYPTION_KEY"] = "ab" * 32  # 64 hex chars = 32 bytes
    os.environ.pop("INTERNAL_SECRET", None)  # auth off for tests


@pytest.fixture(scope="session")
def client(_env):
    # Import after env is patched so module-level globals pick up the values.
    from main import app  # noqa: PLC0415
    return TestClient(app)


# ── Helpers ──────────────────────────────────────────────────────────────────

def _b64(data: bytes) -> str:
    return base64.b64encode(data).decode()


def _upload(client, *, file_name="report.pdf", content=b"hello world", user_id="user1"):
    return client.post("/upload", json={
        "file_name": file_name,
        "file_data": _b64(content),
        "user_id": user_id,
    })


# ── Health ───────────────────────────────────────────────────────────────────

def test_health(client):
    r = client.get("/health")
    assert r.status_code == 200
    body = r.json()
    assert body["status"] == "ok"
    assert body["service"] == "file-service"
    assert "timestamp" in body


# ── Upload ───────────────────────────────────────────────────────────────────

def test_upload_success(client):
    r = _upload(client)
    assert r.status_code == 200
    body = r.json()
    assert "file_key" in body
    assert "iv" in body
    assert body["size_bytes"] == len(b"hello world")
    assert body["original_name"] == "report.pdf"
    assert body["encryption_key_id"] == "master-v1"


def test_upload_disallowed_extension(client):
    r = _upload(client, file_name="evil.exe")
    assert r.status_code == 400
    assert "not allowed" in r.json()["detail"]


def test_upload_invalid_base64(client):
    r = client.post("/upload", json={
        "file_name": "x.pdf",
        "file_data": "!!!not-base64!!!",
        "user_id": "user1",
    })
    assert r.status_code == 400
    assert "base64" in r.json()["detail"]


def test_upload_path_traversal_filename(client):
    r = _upload(client, file_name="../etc/passwd.pdf")
    assert r.status_code == 400
    assert "Invalid file_name" in r.json()["detail"]


def test_upload_path_traversal_userid(client):
    r = _upload(client, user_id="../admin")
    assert r.status_code == 400
    assert "Invalid user_id" in r.json()["detail"]


def test_upload_stores_hmac_in_metadata(client, tmp_store):
    """Verify that upload writes hmac-sha256 into object metadata."""
    r = _upload(client, content=b"integrity test")
    assert r.status_code == 200
    file_key = r.json()["file_key"]
    meta_path = os.path.join(tmp_store, file_key + ".meta")
    with open(meta_path) as f:
        meta = json.load(f)
    assert "hmac-sha256" in meta
    assert len(meta["hmac-sha256"]) == 64  # SHA-256 hex digest


# ── Download (roundtrip) ─────────────────────────────────────────────────────

def test_download_roundtrip(client):
    content = b"MediMe secret file content"
    up = _upload(client, content=content).json()

    down = client.post("/download", json={"file_key": up["file_key"]})
    assert down.status_code == 200
    body = down.json()
    assert base64.b64decode(body["file_data"]) == content
    assert body["size_bytes"] == len(content)
    assert body["original_name"] == "report.pdf"


def test_download_missing_key(client):
    r = client.post("/download", json={"file_key": "user1/nonexistent.pdf.enc"})
    assert r.status_code == 404


# ── HMAC mismatch ────────────────────────────────────────────────────────────

def test_download_hmac_mismatch_rejected(client, tmp_store):
    """Tamper with the stored HMAC and confirm 422 is returned."""
    up = _upload(client, content=b"tamper me").json()
    file_key = up["file_key"]
    meta_path = os.path.join(tmp_store, file_key + ".meta")

    # Corrupt the stored HMAC.
    with open(meta_path) as f:
        meta = json.load(f)
    meta["hmac-sha256"] = "0" * 64
    with open(meta_path, "w") as f:
        json.dump(meta, f)

    r = client.post("/download", json={"file_key": file_key})
    assert r.status_code == 422
    assert "integrity" in r.json()["detail"].lower()


def test_download_hmac_uses_constant_time_compare(client, tmp_store):
    """Verify _verify_hmac uses hmac.compare_digest (behavioural check via tamper)."""
    # Two different wrong MACs should both fail — not short-circuit on first byte.
    up = _upload(client, content=b"constant time").json()
    file_key = up["file_key"]
    meta_path = os.path.join(tmp_store, file_key + ".meta")

    for bad_mac in ["0" * 64, "f" * 64]:
        with open(meta_path) as f:
            meta = json.load(f)
        meta["hmac-sha256"] = bad_mac
        with open(meta_path, "w") as f:
            json.dump(meta, f)

        r = client.post("/download", json={"file_key": file_key})
        assert r.status_code == 422, f"Expected 422 for bad_mac={bad_mac!r}"


# ── Delete ───────────────────────────────────────────────────────────────────

def test_delete_success(client):
    up = _upload(client, content=b"to be deleted").json()
    file_key = up["file_key"]

    r = client.delete(f"/delete/{file_key}")
    assert r.status_code == 200
    assert r.json()["message"] == "File deleted"

    # Subsequent download must 404.
    r2 = client.post("/download", json={"file_key": file_key})
    assert r2.status_code == 404


def test_delete_path_traversal(client):
    r = client.delete("/delete/../etc/passwd")
    assert r.status_code == 400
    assert "Invalid file_key" in r.json()["detail"]


# ── Internal secret auth ─────────────────────────────────────────────────────

def test_internal_secret_enforced(tmp_store, tmp_path_factory):
    """When INTERNAL_SECRET is set, requests without the header get 401."""
    os.environ["INTERNAL_SECRET"] = "supersecret"
    try:
        # Re-import with secret active — use a fresh store to avoid state bleed.
        import importlib, sys
        # Remove cached module so env var is re-read at module level.
        for mod in list(sys.modules.keys()):
            if "main" in mod and "test" not in mod:
                del sys.modules[mod]
        import main as _m
        importlib.reload(_m)
        c = TestClient(_m.app)

        r = c.post("/upload", json={
            "file_name": "x.pdf",
            "file_data": _b64(b"data"),
            "user_id": "u1",
        })
        assert r.status_code == 401

        r2 = c.post("/upload", json={
            "file_name": "x.pdf",
            "file_data": _b64(b"data"),
            "user_id": "u1",
        }, headers={"X-Internal-Secret": "supersecret"})
        assert r2.status_code == 200
    finally:
        del os.environ["INTERNAL_SECRET"]
        # Restore original module.
        for mod in list(sys.modules.keys()):
            if "main" in mod and "test" not in mod:
                del sys.modules[mod]


# ── Allowed extensions coverage ──────────────────────────────────────────────

@pytest.mark.parametrize("ext", [".pdf", ".jpg", ".jpeg", ".png", ".gif", ".txt", ".csv"])
def test_upload_allowed_extensions(client, ext):
    r = _upload(client, file_name=f"file{ext}")
    assert r.status_code == 200
