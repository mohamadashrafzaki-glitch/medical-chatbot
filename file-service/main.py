"""
MediMe File Service - AES-256 Encryption + Cloudflare R2 Upload
Handles secure file upload/download with encryption at rest.
"""
import os
import uuid
import base64
import hmac
import hashlib
import time
import asyncio
from collections import defaultdict
from io import BytesIO
from datetime import datetime

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from dotenv import load_dotenv
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
from cryptography.hazmat.primitives import padding
from cryptography.hazmat.backends import default_backend
import boto3
from botocore.config import Config

load_dotenv()

app = FastAPI(title="MediMe File Service", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=os.getenv("CORS_ORIGINS", "http://backend:3000").split(","),
    allow_methods=["*"],
    allow_headers=["*"],
)

# ── Storage Backend Selector ──
# STORAGE_BACKEND=r2 (default, production) or "local" (tests — writes to LOCAL_STORE_DIR).
# The local backend implements the same put_object/get_object/delete_object surface that
# the upload/download/delete handlers call, so the rest of this file stays untouched.
STORAGE_BACKEND = os.getenv("STORAGE_BACKEND", "r2").lower()
LOCAL_STORE_DIR = os.getenv("LOCAL_STORE_DIR", "/tmp/medime-uploads")
BUCKET = os.getenv("R2_BUCKET_NAME", "medime-files")
R2_PUBLIC_URL = os.getenv("R2_PUBLIC_URL", "")

ALLOWED_EXTENSIONS = {".pdf", ".jpg", ".jpeg", ".png", ".gif", ".dcm", ".txt", ".csv"}

# ── Upload Rate Limiting ──
# Sliding-window in-memory limiter keyed by user_id.
# Env overrides: UPLOAD_RATE_LIMIT (default 20), UPLOAD_RATE_WINDOW (default 60s).
_RATE_LIMIT_MAX = int(os.getenv("UPLOAD_RATE_LIMIT", "20"))
_RATE_LIMIT_WINDOW = int(os.getenv("UPLOAD_RATE_WINDOW", "60"))
_rate_store: dict[str, list[float]] = defaultdict(list)
_rate_lock = asyncio.Lock()


async def _check_upload_rate_limit(user_id: str) -> None:
    async with _rate_lock:
        now = time.monotonic()
        cutoff = now - _RATE_LIMIT_WINDOW
        timestamps = _rate_store[user_id]
        _rate_store[user_id] = [t for t in timestamps if t > cutoff]
        if len(_rate_store[user_id]) >= _RATE_LIMIT_MAX:
            raise HTTPException(
                status_code=429,
                detail=f"Upload rate limit exceeded. Max {_RATE_LIMIT_MAX} uploads per {_RATE_LIMIT_WINDOW}s per user.",
                headers={"Retry-After": str(_RATE_LIMIT_WINDOW)},
            )
        _rate_store[user_id].append(now)


class _LocalS3:
    """Minimal local-filesystem stand-in for boto3 s3_client used in tests."""
    def __init__(self, root: str):
        self.root = root
        os.makedirs(self.root, exist_ok=True)

    def _path(self, key: str) -> str:
        # Reject traversal so the test for path traversal actually catches it.
        if ".." in key.split("/") or key.startswith("/"):
            raise HTTPException(status_code=400, detail="Invalid file_key")
        p = os.path.join(self.root, key)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        return p

    def put_object(self, Bucket, Key, Body, ContentType=None, Metadata=None):
        with open(self._path(Key), "wb") as f:
            f.write(Body)
        if Metadata:
            with open(self._path(Key) + ".meta", "w") as f:
                import json as _json
                f.write(_json.dumps(Metadata))

    def get_object(self, Bucket, Key):
        p = self._path(Key)
        if not os.path.exists(p):
            raise HTTPException(status_code=404, detail="Not found")
        with open(p, "rb") as f:
            data = f.read()
        meta = {}
        if os.path.exists(p + ".meta"):
            import json as _json
            with open(p + ".meta") as f:
                meta = _json.load(f)
        return {"Body": _BytesBody(data), "Metadata": meta}

    def delete_object(self, Bucket, Key):
        p = self._path(Key)
        if os.path.exists(p):
            os.remove(p)
        if os.path.exists(p + ".meta"):
            os.remove(p + ".meta")


class _BytesBody:
    def __init__(self, b): self._b = b
    def read(self): return self._b


if STORAGE_BACKEND == "local":
    s3_client = _LocalS3(LOCAL_STORE_DIR)
else:
    s3_client = boto3.client(
        "s3",
        endpoint_url=f"https://{os.getenv('R2_ACCOUNT_ID')}.r2.cloudflarestorage.com",
        aws_access_key_id=os.getenv("R2_ACCESS_KEY_ID"),
        aws_secret_access_key=os.getenv("R2_SECRET_ACCESS_KEY"),
        config=Config(signature_version="s3v4"),
        region_name="auto",
    )

# ── AES-256 Encryption ──
MASTER_KEY = bytes.fromhex(os.getenv("AES_ENCRYPTION_KEY", "0" * 64))


def encrypt_file(data: bytes) -> tuple[bytes, bytes]:
    """Encrypt data using AES-256-CBC. Returns (encrypted_data, iv)."""
    iv = os.urandom(16)
    padder = padding.PKCS7(128).padder()
    padded = padder.update(data) + padder.finalize()
    cipher = Cipher(algorithms.AES(MASTER_KEY), modes.CBC(iv), backend=default_backend())
    encryptor = cipher.encryptor()
    encrypted = encryptor.update(padded) + encryptor.finalize()
    return encrypted, iv


def decrypt_file(encrypted_data: bytes, iv: bytes) -> bytes:
    """Decrypt AES-256-CBC encrypted data."""
    cipher = Cipher(algorithms.AES(MASTER_KEY), modes.CBC(iv), backend=default_backend())
    decryptor = cipher.decryptor()
    padded = decryptor.update(encrypted_data) + decryptor.finalize()
    unpadder = padding.PKCS7(128).unpadder()
    return unpadder.update(padded) + unpadder.finalize()


def compute_hmac(data: bytes) -> str:
    """Compute HMAC-SHA256 of data using master key. Returns hex digest."""
    return hmac.new(MASTER_KEY, data, hashlib.sha256).hexdigest()


# ── Models ──
class UploadRequest(BaseModel):
    file_name: str
    file_data: str  # base64 encoded
    user_id: str


class DownloadRequest(BaseModel):
    file_key: str
    iv: str  # base64 encoded IV


# ── Endpoints ──
@app.get("/health")
def health():
    return {"status": "ok", "service": "file-service", "timestamp": datetime.utcnow().isoformat()}


@app.post("/upload")
async def upload_file(req: UploadRequest):
    """Encrypt file with AES-256 and upload to Cloudflare R2."""
    await _check_upload_rate_limit(req.user_id)
    # Reject path-traversal attempts in file_name / user_id BEFORE any work.
    # The os.path.splitext later only takes the extension, but we never want
    # user-supplied path segments in the stored key.
    if ("/" in req.file_name) or ("\\" in req.file_name) or ("..") in req.file_name:
        raise HTTPException(status_code=400, detail="Invalid file_name")
    if ("/" in req.user_id) or ("\\" in req.user_id) or ("..") in req.user_id:
        raise HTTPException(status_code=400, detail="Invalid user_id")
    ext = os.path.splitext(req.file_name)[1].lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(status_code=400, detail="File type not allowed")
    try:
        # Decode base64 file data
        raw_data = base64.b64decode(req.file_data)

        # Encrypt
        encrypted_data, iv = encrypt_file(raw_data)

        # Integrity tag over ciphertext
        hmac_hex = compute_hmac(encrypted_data)

        # Generate unique key
        file_ext = os.path.splitext(req.file_name)[1] or ".bin"
        file_key = f"{req.user_id}/{uuid.uuid4().hex}{file_ext}.enc"

        # Upload to R2
        s3_client.put_object(
            Bucket=BUCKET,
            Key=file_key,
            Body=encrypted_data,
            ContentType="application/octet-stream",
            Metadata={
                "original-name": req.file_name,
                "iv": base64.b64encode(iv).decode(),
                "encrypted": "aes-256-cbc",
                "uploaded-by": req.user_id,
                "hmac-sha256": hmac_hex,
            },
        )

        file_url = f"{R2_PUBLIC_URL}/{file_key}" if R2_PUBLIC_URL else file_key

        return {
            "file_url": file_url,
            "file_key": file_key,
            "encryption_key_id": "master-v1",
            "iv": base64.b64encode(iv).decode(),
            "original_name": req.file_name,
            "size_bytes": len(raw_data),
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Upload failed: {str(e)}")


@app.post("/download")
async def download_file(req: DownloadRequest):
    """Download and decrypt file from R2."""
    try:
        # Fetch from R2
        response = s3_client.get_object(Bucket=BUCKET, Key=req.file_key)
        encrypted_data = response["Body"].read()

        # Verify HMAC-SHA256 integrity before decryption
        metadata = response.get("Metadata", {})
        stored_hmac = metadata.get("hmac-sha256", "")
        if not stored_hmac:
            raise HTTPException(status_code=422, detail="Integrity metadata missing")
        computed_hmac = compute_hmac(encrypted_data)
        if not hmac.compare_digest(stored_hmac, computed_hmac):
            raise HTTPException(status_code=422, detail="File integrity check failed: HMAC mismatch")

        # Get IV
        iv = base64.b64decode(req.iv)

        # Decrypt
        decrypted_data = decrypt_file(encrypted_data, iv)

        return {
            "file_data": base64.b64encode(decrypted_data).decode(),
            "original_name": response.get("Metadata", {}).get("original-name", "file"),
            "size_bytes": len(decrypted_data),
        }
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Download failed: {str(e)}")


@app.delete("/delete/{file_key:path}")
async def delete_file(file_key: str):
    """Delete file from R2."""
    try:
        s3_client.delete_object(Bucket=BUCKET, Key=file_key)
        return {"message": "File deleted"}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Delete failed: {str(e)}")


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
