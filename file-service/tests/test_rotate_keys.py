"""pytest: key-rotation logic for scripts/rotate_keys.py.

Uses _LocalS3 shim (STORAGE_BACKEND=local) — no R2 credentials required.
"""
import base64
import os
import pathlib
import sys

import pytest

# scripts/ sits two levels above this file (repo-root/scripts/)
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / "scripts"))

os.environ.setdefault("STORAGE_BACKEND", "local")
os.environ.setdefault("AES_ENCRYPTION_KEY", "ab" * 32)
os.environ.setdefault("INTERNAL_SECRET", "")

from main import _LocalS3  # noqa: E402  (env must be set first)
from rotate_keys import _compute_hmac, _decrypt, _encrypt, rotate_object  # noqa: E402

OLD_KEY = bytes.fromhex("aa" * 32)
NEW_KEY = bytes.fromhex("bb" * 32)
NEW_HMAC_KEY = bytes.fromhex("cc" * 32)
BUCKET = "test-bucket"
PLAINTEXT = b"sensitive patient record"


def _seed(store: _LocalS3, obj_key: str, plaintext: bytes = PLAINTEXT) -> None:
    """Encrypt plaintext with OLD_KEY and store with correct R2 metadata."""
    ct, iv = _encrypt(plaintext, OLD_KEY)
    store.put_object(
        Bucket=BUCKET,
        Key=obj_key,
        Body=ct,
        ContentType="application/octet-stream",
        Metadata={
            "original-name": "record.pdf",
            "iv": base64.b64encode(iv).decode(),
            "hmac-sha256": _compute_hmac(ct, OLD_KEY),
            "encrypted": "aes-256-cbc",
            "uploaded-by": "user1",
        },
    )


# ── Core rotation correctness ──────────────────────────────────────────────────

def test_rotate_decrypts_with_new_key(tmp_path):
    """File must decrypt correctly under NEW_KEY after rotation."""
    store = _LocalS3(str(tmp_path))
    _seed(store, "file.pdf.enc")

    rotate_object(store, BUCKET, "file.pdf.enc", OLD_KEY, NEW_KEY, NEW_HMAC_KEY)

    resp = store.get_object(Bucket=BUCKET, Key="file.pdf.enc")
    new_ct = resp["Body"].read()
    new_iv = base64.b64decode(resp["Metadata"]["iv"])
    assert _decrypt(new_ct, new_iv, NEW_KEY) == PLAINTEXT


def test_rotate_updates_iv(tmp_path):
    """Rotation produces a fresh random IV — old IV must not survive."""
    store = _LocalS3(str(tmp_path))
    ct0, iv0 = _encrypt(PLAINTEXT, OLD_KEY)
    old_iv_b64 = base64.b64encode(iv0).decode()
    store.put_object(
        Bucket=BUCKET, Key="iv.txt.enc", Body=ct0, ContentType="application/octet-stream",
        Metadata={"iv": old_iv_b64, "hmac-sha256": _compute_hmac(ct0, OLD_KEY)},
    )

    rotate_object(store, BUCKET, "iv.txt.enc", OLD_KEY, NEW_KEY, NEW_HMAC_KEY)

    new_meta = store.get_object(Bucket=BUCKET, Key="iv.txt.enc")["Metadata"]
    assert new_meta["iv"] != old_iv_b64


def test_rotate_updates_hmac(tmp_path):
    """Rotation writes a new HMAC computed under NEW_HMAC_KEY."""
    store = _LocalS3(str(tmp_path))
    _seed(store, "hmac.txt.enc")

    rotate_object(store, BUCKET, "hmac.txt.enc", OLD_KEY, NEW_KEY, NEW_HMAC_KEY)

    resp = store.get_object(Bucket=BUCKET, Key="hmac.txt.enc")
    new_ct = resp["Body"].read()
    expected = _compute_hmac(new_ct, NEW_HMAC_KEY)
    assert resp["Metadata"]["hmac-sha256"] == expected


def test_rotate_preserves_passthrough_metadata(tmp_path):
    """Non-crypto metadata fields must survive rotation unchanged."""
    store = _LocalS3(str(tmp_path))
    _seed(store, "meta.pdf.enc")

    rotate_object(store, BUCKET, "meta.pdf.enc", OLD_KEY, NEW_KEY, NEW_HMAC_KEY)

    meta = store.get_object(Bucket=BUCKET, Key="meta.pdf.enc")["Metadata"]
    assert meta["original-name"] == "record.pdf"
    assert meta["uploaded-by"] == "user1"


def test_old_key_cannot_decrypt_after_rotation(tmp_path):
    """Old key must not decrypt new ciphertext — rotation is not reversible."""
    store = _LocalS3(str(tmp_path))
    _seed(store, "rekey.txt.enc")

    rotate_object(store, BUCKET, "rekey.txt.enc", OLD_KEY, NEW_KEY, NEW_HMAC_KEY)

    resp = store.get_object(Bucket=BUCKET, Key="rekey.txt.enc")
    new_ct = resp["Body"].read()
    new_iv = base64.b64decode(resp["Metadata"]["iv"])

    with pytest.raises(Exception):
        _decrypt(new_ct, new_iv, OLD_KEY)
