"""
Tests for HMAC-SHA256 integrity check on upload/download.
Run with: STORAGE_BACKEND=local pytest test_hmac_integrity.py -v
"""
import base64
import os
import json
import pytest

os.environ.setdefault("STORAGE_BACKEND", "local")
os.environ.setdefault("AES_ENCRYPTION_KEY", "a" * 64)
os.environ.setdefault("R2_BUCKET_NAME", "test-bucket")

from fastapi.testclient import TestClient
import main as svc
from main import app, compute_hmac, MASTER_KEY

client = TestClient(app)

SAMPLE_CONTENT = b"Hello MediMe integrity test"
SAMPLE_B64 = base64.b64encode(SAMPLE_CONTENT).decode()


def _upload(tmp_path, content_b64=SAMPLE_B64, file_name="test.pdf", user_id="user1"):
    svc.s3_client = svc._LocalS3(str(tmp_path))
    resp = client.post("/upload", json={
        "file_name": file_name,
        "file_data": content_b64,
        "user_id": user_id,
    })
    assert resp.status_code == 200, resp.text
    return resp.json()


def test_compute_hmac_deterministic():
    data = b"deterministic"
    assert compute_hmac(data) == compute_hmac(data)


def test_compute_hmac_different_inputs():
    assert compute_hmac(b"aaa") != compute_hmac(b"bbb")


def test_compute_hmac_uses_master_key():
    import hmac as _hmac, hashlib
    data = b"key-bound"
    expected = _hmac.new(MASTER_KEY, data, hashlib.sha256).hexdigest()
    assert compute_hmac(data) == expected


def test_upload_stores_hmac_in_metadata(tmp_path):
    result = _upload(tmp_path)
    file_key = result["file_key"]
    meta_path = os.path.join(str(tmp_path), file_key + ".meta")
    assert os.path.exists(meta_path)
    with open(meta_path) as f:
        meta = json.load(f)
    assert "hmac-sha256" in meta
    assert len(meta["hmac-sha256"]) == 64


def test_round_trip_success(tmp_path):
    up = _upload(tmp_path)
    down = client.post("/download", json={"file_key": up["file_key"], "iv": up["iv"]})
    assert down.status_code == 200, down.text
    assert base64.b64decode(down.json()["file_data"]) == SAMPLE_CONTENT


def test_tampered_ciphertext_rejected(tmp_path):
    up = _upload(tmp_path)
    file_key = up["file_key"]
    enc_path = os.path.join(str(tmp_path), file_key)
    with open(enc_path, "rb") as f:
        data = bytearray(f.read())
    data[0] ^= 0xFF
    with open(enc_path, "wb") as f:
        f.write(bytes(data))
    down = client.post("/download", json={"file_key": file_key, "iv": up["iv"]})
    assert down.status_code == 422
    assert "integrity" in down.json()["detail"].lower()


def test_missing_hmac_metadata_legacy_compat(tmp_path):
    """Legacy objects without hmac-sha256 metadata are served with a warning (not rejected).

    Legacy-compat behavior: objects uploaded before HMAC was introduced have no tag.
    The download handler logs a warning and continues so old files remain accessible.
    See F-148 comment in main.py download handler.
    """
    up = _upload(tmp_path)
    file_key = up["file_key"]
    meta_path = os.path.join(str(tmp_path), file_key + ".meta")
    with open(meta_path) as f:
        meta = json.load(f)
    del meta["hmac-sha256"]
    with open(meta_path, "w") as f:
        json.dump(meta, f)
    down = client.post("/download", json={"file_key": file_key, "iv": up["iv"]})
    assert down.status_code == 200
    assert base64.b64decode(down.json()["file_data"]) == SAMPLE_CONTENT
