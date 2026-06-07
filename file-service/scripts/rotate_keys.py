"""Re-encrypt all locally-stored objects from an old AES key to a new AES key.

Usage (local backend):
    STORAGE_BACKEND=local  LOCAL_STORE_DIR=/tmp/medime-uploads \\
    OLD_AES_ENCRYPTION_KEY=<64-hex>  NEW_AES_ENCRYPTION_KEY=<64-hex> \\
    python file-service/scripts/rotate_keys.py

For R2 backend, set R2_* env vars instead of LOCAL_STORE_DIR.
Exits 0 on full success, 1 if any object failed.
"""

import base64
import hashlib
import hmac
import json
import os
import sys

from cryptography.hazmat.primitives import padding
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes


def _decrypt(ct: bytes, iv: bytes, key: bytes) -> bytes:
    cipher = Cipher(algorithms.AES(key), modes.CBC(iv))
    dec = cipher.decryptor()
    padded = dec.update(ct) + dec.finalize()
    unpadder = padding.PKCS7(128).unpadder()
    return unpadder.update(padded) + unpadder.finalize()


def _encrypt(pt: bytes, key: bytes) -> tuple[bytes, bytes]:
    iv = os.urandom(16)
    padder = padding.PKCS7(128).padder()
    padded = padder.update(pt) + padder.finalize()
    cipher = Cipher(algorithms.AES(key), modes.CBC(iv))
    enc = cipher.encryptor()
    return enc.update(padded) + enc.finalize(), iv


def _compute_hmac(ct: bytes, key: bytes) -> str:
    return hmac.new(key, ct, hashlib.sha256).hexdigest()


def rotate_object(s3_client, bucket: str, key: str, old_key: bytes, new_key: bytes, new_hmac_key: bytes) -> None:
    obj = s3_client.get_object(Bucket=bucket, Key=key)
    old_ct = obj["Body"].read()
    meta = dict(obj.get("Metadata", {}))
    iv = base64.b64decode(meta["iv"])

    plaintext = _decrypt(old_ct, iv, old_key)
    new_ct, new_iv = _encrypt(plaintext, new_key)
    new_mac = _compute_hmac(new_ct, new_hmac_key)

    s3_client.put_object(
        Bucket=bucket,
        Key=key,
        Body=new_ct,
        ContentType="application/octet-stream",
        Metadata={
            **meta,
            "iv": base64.b64encode(new_iv).decode(),
            "hmac-sha256": new_mac,
        },
    )


import json as _json


class _LocalS3:
    """Filesystem-backed S3 shim for local dev and tests (mirrors aioboto3 sync API)."""

    def __init__(self, root: str) -> None:
        self.root = root
        os.makedirs(self.root, exist_ok=True)

    def _path(self, key: str) -> str:
        if ".." in key.split("/") or key.startswith("/"):
            raise ValueError("Invalid file_key")
        p = os.path.realpath(os.path.join(self.root, key))
        root_real = os.path.realpath(self.root)
        if not p.startswith(root_real + os.sep) and p != root_real:
            raise ValueError("Invalid file_key")
        os.makedirs(os.path.dirname(p), exist_ok=True)
        return p

    def put_object(self, Bucket, Key, Body, ContentType=None, Metadata=None):
        with open(self._path(Key), "wb") as f:
            f.write(Body)
        if Metadata is not None:
            with open(self._path(Key) + ".meta", "w") as f:
                f.write(_json.dumps(Metadata))

    def get_object(self, Bucket, Key):
        p = self._path(Key)
        with open(p, "rb") as f:
            data = f.read()
        meta = {}
        if os.path.exists(p + ".meta"):
            with open(p + ".meta") as f:
                meta = _json.load(f)

        class _Body:
            def __init__(self, b):
                self._b = b
            def read(self):
                return self._b

        return {"Body": _Body(data), "Metadata": meta}


def _iter_local_keys(store_dir: str):
    """Yield all object keys (relative paths without .meta suffix) in local store."""
    for dirpath, _, filenames in os.walk(store_dir):
        for fname in filenames:
            if fname.endswith(".meta"):
                continue
            abs_path = os.path.join(dirpath, fname)
            yield os.path.relpath(abs_path, store_dir).replace("\\", "/")


def _make_s3_client(storage_backend: str, store_dir: str):
    if storage_backend == "local":
        return _LocalS3(store_dir)

    import boto3
    from botocore.config import Config
    account_id = os.environ["R2_ACCOUNT_ID"]
    return boto3.client(
        "s3",
        endpoint_url=f"https://{account_id}.r2.cloudflarestorage.com",
        aws_access_key_id=os.environ["R2_ACCESS_KEY_ID"],
        aws_secret_access_key=os.environ["R2_SECRET_ACCESS_KEY"],
        config=Config(signature_version="s3v4"),
        region_name="auto",
    )


if __name__ == "__main__":
    old_hex = os.environ.get("OLD_AES_ENCRYPTION_KEY", "")
    new_hex = os.environ.get("NEW_AES_ENCRYPTION_KEY", "")
    if not old_hex or not new_hex:
        print("ERROR: OLD_AES_ENCRYPTION_KEY and NEW_AES_ENCRYPTION_KEY are required", file=sys.stderr)
        sys.exit(1)

    old_key = bytes.fromhex(old_hex)
    new_key = bytes.fromhex(new_hex)
    new_hmac_key = new_key  # derive HMAC key from new AES key by default

    storage_backend = os.getenv("STORAGE_BACKEND", "r2").lower()
    store_dir = os.getenv("LOCAL_STORE_DIR", "/tmp/medime-uploads")
    bucket = os.getenv("R2_BUCKET_NAME", "medime-files")

    s3 = _make_s3_client(storage_backend, store_dir)

    if storage_backend == "local":
        keys = list(_iter_local_keys(store_dir))
    else:
        # For R2, accept a manifest file as argv[1]
        if len(sys.argv) < 2:
            print("ERROR: R2 backend requires a manifest file argument", file=sys.stderr)
            sys.exit(1)
        with open(sys.argv[1]) as fh:
            keys = [line.strip() for line in fh if line.strip()]

    if not keys:
        print("No objects found — nothing to rotate.")
        sys.exit(0)

    errors: list[tuple[str, str]] = []
    for key in keys:
        try:
            rotate_object(s3, bucket, key, old_key, new_key, new_hmac_key)
            print(f"OK  {key}")
        except Exception as exc:
            errors.append((key, str(exc)))
            print(f"ERR {key}: {exc}")

    if errors:
        print(f"\n{len(errors)} object(s) failed:", file=sys.stderr)
        for k, e in errors:
            print(f"  {k}: {e}", file=sys.stderr)
        sys.exit(1)

    print(f"\nAll {len(keys)} object(s) re-encrypted successfully.")
