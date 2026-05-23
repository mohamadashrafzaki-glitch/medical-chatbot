"""
pytest suite: AES-256-CBC encrypt→upload→download→decrypt round-trip.
Runs with STORAGE_BACKEND=local — no R2 credentials required.
"""
import base64
import json
import os
import pathlib

import pytest

# Configure env before any app import
os.environ.setdefault("STORAGE_BACKEND", "local")
os.environ.setdefault("AES_ENCRYPTION_KEY", "ab" * 32)   # 64 hex chars = 32 bytes
os.environ.setdefault("HMAC_KEY", "cd" * 32)
os.environ.setdefault("FILE_SERVICE_SECRET", "")           # disable auth for tests

from fastapi.testclient import TestClient  # noqa: E402 (import after env setup)
import main  # noqa: E402
from main import app, compute_hmac, decrypt_file, encrypt_file  # noqa: E402

client = TestClient(app)

# Minimal magic-byte prefixes recognised by libmagic
_PDF_BYTES = b"%PDF-1.4 fake pdf content for testing"
_TXT_BYTES = b"plain text file content"

_PDF_B64 = base64.b64encode(_PDF_BYTES).decode()
_TXT_B64 = base64.b64encode(_TXT_BYTES).decode()


# ── Unit: crypto primitives ────────────────────────────────────────────────────

def test_encrypt_decrypt_roundtrip():
    data = b"MediMe patient record payload"
    ciphertext, iv = encrypt_file(data)
    assert ciphertext != data
    assert decrypt_file(ciphertext, iv) == data


def test_iv_is_16_bytes():
    _, iv = encrypt_file(b"any data")
    assert len(iv) == 16


def test_iv_uniqueness_across_10_uploads():
    """Each encrypt call must generate a fresh random IV."""
    ivs = {encrypt_file(b"same payload")[1] for _ in range(10)}
    assert len(ivs) == 10, "IVs must never repeat across uploads"


def test_hmac_changes_with_ciphertext():
    ct1, _ = encrypt_file(b"data A")
    ct2, _ = encrypt_file(b"data B")
    assert compute_hmac(ct1) != compute_hmac(ct2)


def test_compute_hmac_is_public_alias():
    """compute_hmac must be the public-facing alias of _compute_hmac."""
    ct, _ = encrypt_file(b"alias check")
    assert compute_hmac(ct) == main._compute_hmac(ct)


def test_hmac_key_separation():
    """HMAC_KEY and AES_ENCRYPTION_KEY must produce different MACs for same ciphertext."""
    ct, _ = encrypt_file(b"key separation test")
    aes_key = bytes.fromhex(os.environ["AES_ENCRYPTION_KEY"])
    hmac_key = bytes.fromhex(os.environ["HMAC_KEY"])
    assert aes_key != hmac_key, "Test env must use distinct AES and HMAC keys"

    import hashlib as _hashlib
    import hmac as _hmac
    mac_with_aes = _hmac.new(aes_key, ct, _hashlib.sha256).hexdigest()
    mac_with_hmac = _hmac.new(hmac_key, ct, _hashlib.sha256).hexdigest()
    # The service uses _HMAC_KEY; its output must match mac_with_hmac, not mac_with_aes.
    assert compute_hmac(ct) == mac_with_hmac
    assert compute_hmac(ct) != mac_with_aes


def test_download_legacy_object_without_hmac_tag(tmp_path, monkeypatch):
    """Objects stored before HMAC was added must still download (warning logged, no 422)."""
    monkeypatch.setenv("LOCAL_STORE_DIR", str(tmp_path))
    monkeypatch.setattr(main, "_local_s3_instance", main._LocalS3(str(tmp_path)))

    up = client.post("/upload", json={"file_name": "legacy.txt", "file_data": _TXT_B64, "user_id": "u_legacy"})
    assert up.status_code == 200
    key = up.json()["file_key"]

    # Strip the hmac-sha256 field from stored metadata to simulate a legacy object.
    meta_path = pathlib.Path(str(tmp_path / key) + ".meta")
    meta = json.loads(meta_path.read_text())
    meta.pop("hmac-sha256", None)
    meta_path.write_text(json.dumps(meta))

    down = client.post("/download", json={"file_key": key})
    assert down.status_code == 200, "Legacy objects without HMAC must still be downloadable"
    assert base64.b64decode(down.json()["file_data"]) == _TXT_BYTES


# ── Integration: HTTP endpoints ────────────────────────────────────────────────

def test_health():
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json()["status"] == "ok"


def test_metrics_endpoint_exposed():
    r = client.get("/metrics")
    assert r.status_code == 200
    assert "file_service_uploads_total" in r.text
    assert "file_service_decrypt_failures_total" in r.text


def test_upload_returns_file_key_and_iv():
    r = client.post("/upload", json={"file_name": "report.pdf", "file_data": _PDF_B64, "user_id": "u1"})
    assert r.status_code == 200
    body = r.json()
    assert "file_key" in body
    assert "iv" in body
    assert body["file_key"].endswith(".enc")


def test_full_roundtrip_pdf(tmp_path, monkeypatch):
    monkeypatch.setenv("LOCAL_STORE_DIR", str(tmp_path))
    monkeypatch.setattr(main, "s3_client", main._LocalS3(str(tmp_path)))

    up = client.post("/upload", json={"file_name": "lab.pdf", "file_data": _PDF_B64, "user_id": "u2"})
    assert up.status_code == 200
    key, iv = up.json()["file_key"], up.json()["iv"]

    down = client.post("/download", json={"file_key": key, "iv": iv})
    assert down.status_code == 200
    assert down.json()["file_data"] == _PDF_B64


def test_hmac_stored_in_metadata(tmp_path, monkeypatch):
    monkeypatch.setenv("LOCAL_STORE_DIR", str(tmp_path))
    monkeypatch.setattr(main, "_local_s3_instance", main._LocalS3(str(tmp_path)))

    up = client.post("/upload", json={"file_name": "note.txt", "file_data": _TXT_B64, "user_id": "u3"})
    assert up.status_code == 200
    key = up.json()["file_key"]

    meta_path = pathlib.Path(str(tmp_path / key) + ".meta")
    meta = json.loads(meta_path.read_text())
    assert "hmac-sha256" in meta, "HMAC must be stored in R2 metadata"
    assert len(meta["hmac-sha256"]) == 64, "HMAC must be SHA-256 hex (64 chars)"


def test_download_rejects_tampered_ciphertext(tmp_path, monkeypatch):
    """Download must return 422 when stored ciphertext is corrupted."""
    monkeypatch.setenv("LOCAL_STORE_DIR", str(tmp_path))
    monkeypatch.setattr(main, "_local_s3_instance", main._LocalS3(str(tmp_path)))

    up = client.post("/upload", json={"file_name": "scan.txt", "file_data": _TXT_B64, "user_id": "u4"})
    assert up.status_code == 200
    key, iv = up.json()["file_key"], up.json()["iv"]

    enc_path = pathlib.Path(str(tmp_path / key))
    raw = enc_path.read_bytes()
    enc_path.write_bytes(raw[:-8] + b"\xff\xff\xff\xff\xff\xff\xff\xff")

    down = client.post("/download", json={"file_key": key, "iv": iv})
    assert down.status_code == 422, "Tampered file must be rejected with 422"


def test_upload_rejects_disallowed_extension():
    r = client.post("/upload", json={"file_name": "payload.exe", "file_data": _TXT_B64, "user_id": "u5"})
    assert r.status_code == 400


def test_upload_rejects_path_traversal_in_filename():
    r = client.post("/upload", json={"file_name": "../etc/passwd.pdf", "file_data": _PDF_B64, "user_id": "u6"})
    assert r.status_code == 400


def test_upload_rejects_path_traversal_in_user_id():
    r = client.post("/upload", json={"file_name": "ok.txt", "file_data": _TXT_B64, "user_id": "../../admin"})
    assert r.status_code == 400


def test_stream_upload_roundtrip(tmp_path, monkeypatch):
    monkeypatch.setenv("LOCAL_STORE_DIR", str(tmp_path))
    monkeypatch.setattr(main, "_local_s3_instance", main._LocalS3(str(tmp_path)))

    up = client.post(
        "/upload/stream",
        files={"file": ("record.txt", _TXT_BYTES, "text/plain")},
        data={"user_id": "u7"},
    )
    assert up.status_code == 200
    key, iv = up.json()["file_key"], up.json()["iv"]

    down = client.post("/download", json={"file_key": key, "iv": iv})
    assert down.status_code == 200
    assert base64.b64decode(down.json()["file_data"]) == _TXT_BYTES


def test_iv_uniqueness_via_http(tmp_path, monkeypatch):
    """Each upload must produce a distinct IV even for identical plaintext."""
    monkeypatch.setenv("LOCAL_STORE_DIR", str(tmp_path))
    monkeypatch.setattr(main, "s3_client", main._LocalS3(str(tmp_path)))

    ivs = set()
    for _ in range(5):
        r = client.post("/upload", json={"file_name": "doc.txt", "file_data": _TXT_B64, "user_id": "u8"})
        assert r.status_code == 200
        ivs.add(r.json()["iv"])
    assert len(ivs) == 5, "IVs returned by /upload must be unique across requests"


# ── Shared-secret enforcement ──────────────────────────────────────────────────

def test_file_service_secret_missing_returns_401(monkeypatch):
    # Patch module variable directly — avoids prometheus re-registration on reload.
    monkeypatch.setattr(main, "INTERNAL_SECRET", "test-secret-abc")
    r = client.post("/upload", json={"file_name": "doc.txt", "file_data": _TXT_B64, "user_id": "u1"})
    assert r.status_code == 401


def test_file_service_secret_correct_header_passes(monkeypatch):
    monkeypatch.setattr(main, "INTERNAL_SECRET", "test-secret-abc")
    r = client.post("/upload",
        json={"file_name": "doc.txt", "file_data": _TXT_B64, "user_id": "u2"},
        headers={"X-Internal-Secret": "test-secret-abc"})
    assert r.status_code != 401


# ── Key versioning ─────────────────────────────────────────────────────────────

def test_upload_returns_active_key_id(tmp_path, monkeypatch):
    """Upload response must include the real ACTIVE_KEY_ID, not a hardcoded string."""
    monkeypatch.setattr(main, "_local_s3_instance", main._LocalS3(str(tmp_path)))
    r = client.post("/upload", json={"file_name": "doc.txt", "file_data": _TXT_B64, "user_id": "kv1"})
    assert r.status_code == 200
    assert r.json()["encryption_key_id"] == main.ACTIVE_KEY_ID


def test_key_id_stored_in_object_metadata(tmp_path, monkeypatch):
    """R2 object metadata must contain key-id so rotation can track which key encrypted which object."""
    monkeypatch.setattr(main, "_local_s3_instance", main._LocalS3(str(tmp_path)))
    r = client.post("/upload", json={"file_name": "doc.txt", "file_data": _TXT_B64, "user_id": "kv2"})
    assert r.status_code == 200
    key = r.json()["file_key"]
    meta = json.loads(pathlib.Path(str(tmp_path / key) + ".meta").read_text())
    assert meta.get("key-id") == main.ACTIVE_KEY_ID


def test_key_rotation_roundtrip(tmp_path, monkeypatch):
    """
    Simulate a key rotation lifecycle:
    1. Upload file with master-v1 active.
    2. Add master-v2 and make it the active key.
    3. Upload another file — it uses master-v2.
    4. Both files must decrypt while registry holds both keys.
    5. Retire master-v1: file encrypted with it must fail with 422.
    """
    key1 = bytes.fromhex("aa" * 32)
    key2 = bytes.fromhex("bb" * 32)

    store = main._LocalS3(str(tmp_path))
    monkeypatch.setattr(main, "_local_s3_instance", store)
    monkeypatch.setattr(main, "_key_registry", {"master-v1": key1})
    monkeypatch.setattr(main, "ACTIVE_KEY_ID", "master-v1")

    r1 = client.post("/upload", json={"file_name": "old.txt", "file_data": _TXT_B64, "user_id": "kv3"})
    assert r1.status_code == 200
    file_key_v1 = r1.json()["file_key"]
    assert r1.json()["encryption_key_id"] == "master-v1"

    monkeypatch.setattr(main, "_key_registry", {"master-v1": key1, "master-v2": key2})
    monkeypatch.setattr(main, "ACTIVE_KEY_ID", "master-v2")

    r2 = client.post("/upload", json={"file_name": "new.txt", "file_data": _TXT_B64, "user_id": "kv3"})
    assert r2.status_code == 200
    file_key_v2 = r2.json()["file_key"]
    assert r2.json()["encryption_key_id"] == "master-v2"

    d1 = client.post("/download", json={"file_key": file_key_v1})
    assert d1.status_code == 200
    assert base64.b64decode(d1.json()["file_data"]) == _TXT_BYTES

    d2 = client.post("/download", json={"file_key": file_key_v2})
    assert d2.status_code == 200
    assert base64.b64decode(d2.json()["file_data"]) == _TXT_BYTES

    monkeypatch.setattr(main, "_key_registry", {"master-v2": key2})
    d1_retired = client.post("/download", json={"file_key": file_key_v1})
    assert d1_retired.status_code == 422, "File encrypted with retired key must return 422"


def test_download_rejects_unknown_key_id(tmp_path, monkeypatch):
    """Download must return 422 when the object's key-id is not in the key registry."""
    monkeypatch.setattr(main, "_local_s3_instance", main._LocalS3(str(tmp_path)))

    r = client.post("/upload", json={"file_name": "secret.txt", "file_data": _TXT_B64, "user_id": "kv4"})
    assert r.status_code == 200
    key = r.json()["file_key"]

    meta_path = pathlib.Path(str(tmp_path / key) + ".meta")
    meta = json.loads(meta_path.read_text())
    meta["key-id"] = "ghost-v99"
    meta_path.write_text(json.dumps(meta))

    d = client.post("/download", json={"file_key": key})
    assert d.status_code == 422


def test_legacy_object_without_key_id_falls_back_to_master_v1(tmp_path, monkeypatch):
    """Objects without key-id metadata must still decrypt using master-v1 as fallback."""
    monkeypatch.setattr(main, "_local_s3_instance", main._LocalS3(str(tmp_path)))

    r = client.post("/upload", json={"file_name": "legacy.txt", "file_data": _TXT_B64, "user_id": "kv5"})
    assert r.status_code == 200
    key = r.json()["file_key"]

    meta_path = pathlib.Path(str(tmp_path / key) + ".meta")
    meta = json.loads(meta_path.read_text())
    del meta["key-id"]
    meta_path.write_text(json.dumps(meta))

    d = client.post("/download", json={"file_key": key})
    assert d.status_code == 200, "Legacy objects without key-id must decrypt via master-v1 fallback"
    assert base64.b64decode(d.json()["file_data"]) == _TXT_BYTES


def test_stream_upload_stores_key_id(tmp_path, monkeypatch):
    """Stream upload must store key-id in metadata, same as JSON upload."""
    monkeypatch.setattr(main, "_local_s3_instance", main._LocalS3(str(tmp_path)))

    up = client.post(
        "/upload/stream",
        files={"file": ("note.txt", _TXT_BYTES, "text/plain")},
        data={"user_id": "kv6"},
    )
    assert up.status_code == 200
    assert up.json()["encryption_key_id"] == main.ACTIVE_KEY_ID

    key = up.json()["file_key"]
    meta = json.loads(pathlib.Path(str(tmp_path / key) + ".meta").read_text())
    assert meta.get("key-id") == main.ACTIVE_KEY_ID


# ── DICOM (.dcm) MIME detection ────────────────────────────────────────────────
#
# Clinical context: .dcm files are DICOM medical images (X-rays, CT, MRI).
# libmagic detects standard Part-10 DICOM via "DICM" magic at offset 128.
# Legacy ACR-NEMA files (no preamble) fall back to application/octet-stream.
# Both must be accepted; non-DICOM binary (e.g. JPEG) with .dcm must be rejected.

# Standard DICOM Part 10: 128-byte zero preamble + "DICM" magic bytes
_DCM_BYTES = b"\x00" * 128 + b"DICM" + b"\x00" * 32
_DCM_B64 = base64.b64encode(_DCM_BYTES).decode()

# Minimal JPEG bytes (SOI marker) — intentionally wrong content for .dcm
_JPEG_BYTES = b"\xff\xd8\xff\xe0" + b"\x00" * 20
_JPEG_B64 = base64.b64encode(_JPEG_BYTES).decode()


def test_dcm_mime_detection_standard(tmp_path, monkeypatch):
    """Standard DICOM Part 10 bytes (DICM magic at offset 128) must be accepted for .dcm."""
    monkeypatch.setattr(main, "_local_s3_instance", main._LocalS3(str(tmp_path)))
    r = client.post("/upload", json={
        "file_name": "scan.dcm", "file_data": _DCM_B64, "user_id": "dcm1",
    })
    # libmagic detects DICOM bytes as application/dicom → accepted
    assert r.status_code == 200, (
        f"Standard DICOM bytes must be accepted for .dcm, got {r.status_code}: {r.text}"
    )
    assert r.json()["file_key"].endswith(".dcm.enc")


def test_dcm_roundtrip(tmp_path, monkeypatch):
    """DICOM file must survive encrypt→upload→download→decrypt roundtrip."""
    monkeypatch.setattr(main, "_local_s3_instance", main._LocalS3(str(tmp_path)))
    up = client.post("/upload", json={
        "file_name": "mri.dcm", "file_data": _DCM_B64, "user_id": "dcm2",
    })
    assert up.status_code == 200
    key = up.json()["file_key"]

    down = client.post("/download", json={"file_key": key})
    assert down.status_code == 200
    assert base64.b64decode(down.json()["file_data"]) == _DCM_BYTES


def test_dcm_legacy_octet_stream_accepted(tmp_path, monkeypatch):
    """Binary bytes without DICOM preamble (application/octet-stream) must still be
    accepted for .dcm to support legacy ACR-NEMA files."""
    monkeypatch.setattr(main, "_local_s3_instance", main._LocalS3(str(tmp_path)))
    # Raw binary without DICM magic — libmagic returns application/octet-stream
    legacy_bytes = b"\x08\x00\x16\x00" + b"\x00" * 60  # ACR-NEMA-style raw tags
    legacy_b64 = base64.b64encode(legacy_bytes).decode()
    r = client.post("/upload", json={
        "file_name": "legacy.dcm", "file_data": legacy_b64, "user_id": "dcm3",
    })
    assert r.status_code == 200, (
        f"Legacy DICOM (octet-stream) must be accepted for .dcm, got {r.status_code}: {r.text}"
    )


def test_dcm_rejects_jpeg_bytes(tmp_path, monkeypatch):
    """JPEG bytes with .dcm extension must be rejected — byte-level MIME check prevents spoofing."""
    monkeypatch.setattr(main, "_local_s3_instance", main._LocalS3(str(tmp_path)))
    r = client.post("/upload", json={
        "file_name": "fake.dcm", "file_data": _JPEG_B64, "user_id": "dcm4",
    })
    # libmagic detects JPEG bytes as image/jpeg → not in DICOM's allowed set → 400
    assert r.status_code == 400, (
        f"JPEG bytes with .dcm extension must be rejected, got {r.status_code}: {r.text}"
    )
