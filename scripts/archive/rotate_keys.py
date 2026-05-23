# ARCHIVED — superseded by file-service/scripts/rotate_keys.py
#
# This script was an earlier version of the R2 file-rotation tool.
# It used non-standard env var names (OLD_AES / NEW_AES / NEW_HMAC)
# and only supported the R2 backend (no local mode for testing).
#
# Use file-service/scripts/rotate_keys.py instead:
#   - matches env vars used by main.py (OLD_AES_ENCRYPTION_KEY / NEW_AES_ENCRYPTION_KEY)
#   - supports STORAGE_BACKEND=local for offline testing
#   - has full pytest coverage in file-service/tests/test_rotate_keys.py
#
# See scripts/README.md for the full tool inventory.

"""Re-encrypt R2 objects from old AES key to new AES key.

Usage:
    OLD_AES=<hex>  NEW_AES=<hex>  NEW_HMAC=<hex> \\
    R2_ACCOUNT_ID=<id>  R2_ACCESS_KEY_ID=<id>  R2_SECRET_ACCESS_KEY=<secret> \\
    R2_BUCKET_NAME=<bucket> \\
    python scripts/rotate_keys.py /tmp/keys-to-rotate.txt

Each line of the manifest file must be an R2 object key to re-encrypt.
Exits 0 on full success, 1 if any object failed.
"""

import base64
import hashlib
import hmac
import os
import sys

import boto3
from botocore.config import Config
from cryptography.hazmat.primitives import padding
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes


def _load_env():
    """Validate and return required environment variables."""
    required = [
        "OLD_AES",
        "NEW_AES",
        "NEW_HMAC",
        "R2_ACCOUNT_ID",
        "R2_ACCESS_KEY_ID",
        "R2_SECRET_ACCESS_KEY",
        "R2_BUCKET_NAME",
    ]
    missing = [v for v in required if not os.environ.get(v)]
    if missing:
        print(f"ERROR: missing environment variable(s): {', '.join(missing)}", file=sys.stderr)
        sys.exit(1)
    return (
        bytes.fromhex(os.environ["OLD_AES"]),
        bytes.fromhex(os.environ["NEW_AES"]),
        bytes.fromhex(os.environ["NEW_HMAC"]),
    )


def _make_s3_client():
    account_id = os.environ["R2_ACCOUNT_ID"]
    return boto3.client(
        "s3",
        endpoint_url=f"https://{account_id}.r2.cloudflarestorage.com",
        aws_access_key_id=os.environ["R2_ACCESS_KEY_ID"],
        aws_secret_access_key=os.environ["R2_SECRET_ACCESS_KEY"],
        config=Config(signature_version="s3v4"),
        region_name="auto",
    )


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
    meta = obj.get("Metadata", {})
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


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python scripts/rotate_keys.py <manifest-file>", file=sys.stderr)
        sys.exit(1)

    old_key, new_key, new_hmac_key = _load_env()
    s3 = _make_s3_client()
    bucket = os.environ["R2_BUCKET_NAME"]

    manifest_path = sys.argv[1]
    with open(manifest_path) as fh:
        manifest = [line.strip() for line in fh if line.strip()]

    if not manifest:
        print("Manifest is empty — nothing to rotate.")
        sys.exit(0)

    errors: list[tuple[str, str]] = []

    for key in manifest:
        try:
            rotate_object(s3, bucket, key, old_key, new_key, new_hmac_key)
            print(f"OK  {key}")
        except Exception as exc:
            errors.append((key, str(exc)))
            print(f"ERR {key}: {exc}")

    if errors:
        print(f"\n{len(errors)} object(s) failed — do NOT rotate env vars until fixed:")
        for k, e in errors:
            print(f"  {k}: {e}")
        sys.exit(1)

    print(f"\nAll {len(manifest)} object(s) re-encrypted successfully.")
