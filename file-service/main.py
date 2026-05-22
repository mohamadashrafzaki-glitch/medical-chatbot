"""
MediMe File Service - AES-256 Encryption + Cloudflare R2 Upload
Handles secure file upload/download with encryption at rest.
"""
import hashlib
import hmac as _hmac_mod
import os
import uuid
import base64
from datetime import datetime

import magic
from fastapi import FastAPI, File, HTTPException, Request, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import Response
from pydantic import BaseModel
from dotenv import load_dotenv
from slowapi import Limiter, _rate_limit_exceeded_handler
from slowapi.util import get_remote_address
from slowapi.errors import RateLimitExceeded
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
from cryptography.hazmat.primitives import padding
from cryptography.hazmat.backends import default_backend
from prometheus_client import Counter, Histogram, generate_latest, CONTENT_TYPE_LATEST
import aioboto3
from botocore.config import Config

load_dotenv()

app = FastAPI(title="MediMe File Service", version="2.0.0")

_limiter = Limiter(key_func=get_remote_address)
app.state.limiter = _limiter
app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

# ── Shared-secret middleware (defense-in-depth between backend and file-service) ──
# Set FILE_SERVICE_SECRET in env; backend injects it as X-Internal-Secret header.
# Leave empty to disable (e.g., local dev without the header configured).
_INTERNAL_SECRET = os.getenv("FILE_SERVICE_SECRET", "")


@app.middleware("http")
async def require_internal_secret(request: Request, call_next):
    # Exempt: health probe, metrics scrape, CORS preflight
    if request.url.path in ("/health", "/metrics") or request.method == "OPTIONS":
        return await call_next(request)
    if _INTERNAL_SECRET:
        provided = request.headers.get("X-Internal-Secret", "")
        if not _hmac_mod.compare_digest(provided, _INTERNAL_SECRET):
            return Response(status_code=401, content="Unauthorized")
    return await call_next(request)


app.add_middleware(
    CORSMiddleware,
    allow_origins=os.getenv("CORS_ORIGINS", "http://backend:3000").split(","),
    allow_methods=["*"],
    allow_headers=["*"],
)

# ── Prometheus metrics ──
UPLOAD_COUNTER = Counter("file_service_uploads_total", "Total successful uploads")
DOWNLOAD_COUNTER = Counter("file_service_downloads_total", "Total successful downloads")
DECRYPT_FAILURES = Counter("file_service_decrypt_failures_total", "Decrypt / integrity failures")
UPLOAD_LATENCY = Histogram("file_service_upload_seconds", "Upload handler latency in seconds")
DOWNLOAD_LATENCY = Histogram("file_service_download_seconds", "Download handler latency in seconds")


@app.get("/metrics")
async def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


# ── Storage backend selector ──
STORAGE_BACKEND = os.getenv("STORAGE_BACKEND", "r2").lower()
LOCAL_STORE_DIR = os.getenv("LOCAL_STORE_DIR", "/tmp/medime-uploads")
BUCKET = os.getenv("R2_BUCKET_NAME", "medime-files")
R2_PUBLIC_URL = os.getenv("R2_PUBLIC_URL", "")

ALLOWED_EXTENSIONS = {".pdf", ".jpg", ".jpeg", ".png", ".gif", ".dcm", ".txt", ".csv"}

# Canonical MIME types for each allowed extension
_EXT_MIME: dict[str, str] = {
    ".pdf": "application/pdf",
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".png": "image/png",
    ".gif": "image/gif",
    ".dcm": "application/dicom",
    ".txt": "text/plain",
    ".csv": "text/plain",
}


class _BytesBody:
    """Async-compatible body wrapper for the local test backend."""
    def __init__(self, b: bytes):
        self._b = b

    async def read(self) -> bytes:
        return self._b


class _LocalS3:
    """Minimal async local-filesystem stand-in for aioboto3 S3 client, used in tests."""

    def __init__(self, root: str):
        self.root = root
        os.makedirs(self.root, exist_ok=True)

    def _path(self, key: str) -> str:
        if ".." in key.split("/") or key.startswith("/"):
            raise HTTPException(status_code=400, detail="Invalid file_key")
        p = os.path.join(self.root, key)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        return p

    async def put_object(self, Bucket, Key, Body, ContentType=None, Metadata=None):
        with open(self._path(Key), "wb") as f:
            f.write(Body)
        if Metadata:
            import json as _json
            with open(self._path(Key) + ".meta", "w") as f:
                f.write(_json.dumps(Metadata))

    async def get_object(self, Bucket, Key):
        p = self._path(Key)
        if not os.path.exists(p):
            raise HTTPException(status_code=404, detail="Not found")
        with open(p, "rb") as f:
            data = f.read()
        meta: dict = {}
        if os.path.exists(p + ".meta"):
            import json as _json
            with open(p + ".meta") as f:
                meta = _json.load(f)
        return {"Body": _BytesBody(data), "Metadata": meta}

    async def delete_object(self, Bucket, Key):
        p = self._path(Key)
        if os.path.exists(p):
            os.remove(p)
        if os.path.exists(p + ".meta"):
            os.remove(p + ".meta")


class _LocalS3CM:
    """Async context manager wrapping _LocalS3 to match aioboto3's `async with session.client()` API."""

    def __init__(self, instance: _LocalS3):
        self._instance = instance

    async def __aenter__(self) -> _LocalS3:
        return self._instance

    async def __aexit__(self, *_):
        pass


if STORAGE_BACKEND == "local":
    _local_s3_instance = _LocalS3(LOCAL_STORE_DIR)

    def get_s3_client() -> _LocalS3CM:
        return _LocalS3CM(_local_s3_instance)
else:
    _aioboto3_session = aioboto3.Session()

    def get_s3_client():
        return _aioboto3_session.client(
            "s3",
            endpoint_url=f"https://{os.getenv('R2_ACCOUNT_ID')}.r2.cloudflarestorage.com",
            aws_access_key_id=os.getenv("R2_ACCESS_KEY_ID"),
            aws_secret_access_key=os.getenv("R2_SECRET_ACCESS_KEY"),
            config=Config(signature_version="s3v4"),
            region_name="auto",
        )


# ── AES-256-CBC encryption ──
MASTER_KEY = bytes.fromhex(os.getenv("AES_ENCRYPTION_KEY", "0" * 64))
if MASTER_KEY == bytes(32) and STORAGE_BACKEND != "local":
    import sys
    print(
        "FATAL: AES_ENCRYPTION_KEY is unset or is the zero-key default. "
        "Set a real 64-char hex key before starting in production.",
        file=sys.stderr,
    )
    sys.exit(1)

# HMAC key: separate HMAC_KEY env var recommended; falls back to AES key.
_hmac_key_hex = os.getenv("HMAC_KEY", os.getenv("AES_ENCRYPTION_KEY", "0" * 64))
HMAC_KEY = bytes.fromhex(_hmac_key_hex)


def encrypt_file(data: bytes) -> tuple[bytes, bytes]:
    """Encrypt data using AES-256-CBC. Returns (ciphertext, iv)."""
    iv = os.urandom(16)
    padder = padding.PKCS7(128).padder()
    padded = padder.update(data) + padder.finalize()
    cipher = Cipher(algorithms.AES(MASTER_KEY), modes.CBC(iv), backend=default_backend())
    enc = cipher.encryptor()
    return enc.update(padded) + enc.finalize(), iv


def decrypt_file(ciphertext: bytes, iv: bytes) -> bytes:
    """Decrypt AES-256-CBC ciphertext."""
    cipher = Cipher(algorithms.AES(MASTER_KEY), modes.CBC(iv), backend=default_backend())
    dec = cipher.decryptor()
    padded = dec.update(ciphertext) + dec.finalize()
    unpadder = padding.PKCS7(128).unpadder()
    return unpadder.update(padded) + unpadder.finalize()


def compute_hmac(ciphertext: bytes) -> str:
    """Compute HMAC-SHA256 of ciphertext. Returns hex digest."""
    return _hmac_mod.new(HMAC_KEY, ciphertext, hashlib.sha256).hexdigest()


def verify_hmac(ciphertext: bytes, stored_mac: str) -> bool:
    return _hmac_mod.compare_digest(compute_hmac(ciphertext), stored_mac)


def check_mime(data: bytes, ext: str) -> None:
    """Validate actual bytes match claimed extension via libmagic. Raises 400 on mismatch."""
    expected = _EXT_MIME.get(ext)
    if not expected:
        return
    detected = magic.from_buffer(data, mime=True)
    # DICOM is often reported as application/octet-stream by libmagic
    if ext == ".dcm" and detected in ("application/octet-stream", "application/dicom"):
        return
    # CSV is text/plain
    if ext == ".csv" and detected == "text/plain":
        return
    if detected != expected:
        raise HTTPException(status_code=400, detail=f"MIME mismatch: {ext!r} claimed but content detected as {detected!r}")


def _validate_path_component(value: str, field: str) -> None:
    if "/" in value or "\\" in value or ".." in value:
        raise HTTPException(status_code=400, detail=f"Invalid {field}")


# ── Request models ──
class UploadRequest(BaseModel):
    file_name: str
    file_data: str  # base64-encoded
    user_id: str


class DownloadRequest(BaseModel):
    file_key: str
    iv: str | None = None  # base64-encoded IV; if omitted, read from R2 metadata


# ── Endpoints ──
@app.get("/health")
def health():
    return {"status": "ok", "service": "file-service", "timestamp": datetime.utcnow().isoformat()}


@app.post("/upload")
@_limiter.limit("20/minute")
async def upload_file(request: Request, req: UploadRequest):
    """Encrypt base64-encoded file and upload to R2 with HMAC-SHA256 integrity tag."""
    _validate_path_component(req.file_name, "file_name")
    _validate_path_component(req.user_id, "user_id")
    ext = os.path.splitext(req.file_name)[1].lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(status_code=400, detail="File type not allowed")
    try:
        with UPLOAD_LATENCY.time():
            raw_data = base64.b64decode(req.file_data)
            check_mime(raw_data, ext)
            ciphertext, iv = encrypt_file(raw_data)
            mac = compute_hmac(ciphertext)
            file_key = f"{req.user_id}/{uuid.uuid4().hex}{ext}.enc"
            async with get_s3_client() as s3:
                await s3.put_object(
                    Bucket=BUCKET,
                    Key=file_key,
                    Body=ciphertext,
                    ContentType="application/octet-stream",
                    Metadata={
                        "original-name": req.file_name,
                        "iv": base64.b64encode(iv).decode(),
                        "encrypted": "aes-256-cbc",
                        "uploaded-by": req.user_id,
                        "hmac-sha256": mac,
                    },
                )
        UPLOAD_COUNTER.inc()
        file_url = f"{R2_PUBLIC_URL}/{file_key}" if R2_PUBLIC_URL else file_key
        return {
            "file_url": file_url,
            "file_key": file_key,
            "encryption_key_id": "master-v1",
            "iv": base64.b64encode(iv).decode(),
            "original_name": req.file_name,
            "size_bytes": len(raw_data),
        }
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Upload failed: {str(e)}")


@app.post("/upload/stream")
@_limiter.limit("20/minute")
async def upload_file_stream(
    request: Request,
    file: UploadFile = File(...),
    user_id: str = "anonymous",
):
    """Accept multipart upload to avoid buffering the entire file as a base64 JSON string.

    AES-CBC requires full plaintext for PKCS7 padding, so bytes are read once before
    encryption. Memory reduction vs /upload: no base64 decode overhead, no JSON parse
    of a large string, and no intermediate string allocation (33% size overhead).
    """
    _validate_path_component(user_id, "user_id")
    filename = file.filename or "upload.bin"
    _validate_path_component(filename, "file_name")
    ext = os.path.splitext(filename)[1].lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(status_code=400, detail="File type not allowed")
    try:
        with UPLOAD_LATENCY.time():
            raw_data = await file.read()
            check_mime(raw_data, ext)
            ciphertext, iv = encrypt_file(raw_data)
            mac = compute_hmac(ciphertext)
            file_key = f"{user_id}/{uuid.uuid4().hex}{ext}.enc"
            async with get_s3_client() as s3:
                await s3.put_object(
                    Bucket=BUCKET,
                    Key=file_key,
                    Body=ciphertext,
                    ContentType="application/octet-stream",
                    Metadata={
                        "original-name": filename,
                        "iv": base64.b64encode(iv).decode(),
                        "encrypted": "aes-256-cbc",
                        "uploaded-by": user_id,
                        "hmac-sha256": mac,
                    },
                )
        UPLOAD_COUNTER.inc()
        file_url = f"{R2_PUBLIC_URL}/{file_key}" if R2_PUBLIC_URL else file_key
        return {
            "file_url": file_url,
            "file_key": file_key,
            "encryption_key_id": "master-v1",
            "iv": base64.b64encode(iv).decode(),
            "original_name": filename,
            "size_bytes": len(raw_data),
        }
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Upload failed: {str(e)}")


@app.post("/download")
async def download_file(req: DownloadRequest):
    """Download, verify HMAC-SHA256 integrity, then decrypt file from R2."""
    try:
        with DOWNLOAD_LATENCY.time():
            async with get_s3_client() as s3:
                response = await s3.get_object(Bucket=BUCKET, Key=req.file_key)
            ciphertext = await response["Body"].read()
            meta = response.get("Metadata", {})
            stored_mac = meta.get("hmac-sha256")
            if stored_mac and not verify_hmac(ciphertext, stored_mac):
                DECRYPT_FAILURES.inc()
                raise HTTPException(status_code=422, detail="Integrity check failed: file may be tampered")
            iv_b64 = req.iv or meta.get("iv")
            if not iv_b64:
                raise HTTPException(status_code=422, detail="IV not provided and not found in object metadata")
            iv = base64.b64decode(iv_b64)
            plaintext = decrypt_file(ciphertext, iv)
        DOWNLOAD_COUNTER.inc()
        return {
            "file_data": base64.b64encode(plaintext).decode(),
            "original_name": meta.get("original-name", "file"),
            "size_bytes": len(plaintext),
        }
    except HTTPException:
        raise
    except Exception as e:
        DECRYPT_FAILURES.inc()
        raise HTTPException(status_code=500, detail=f"Download failed: {str(e)}")


@app.delete("/delete/{file_key:path}")
async def delete_file(file_key: str):
    """Delete file from R2."""
    try:
        async with get_s3_client() as s3:
            await s3.delete_object(Bucket=BUCKET, Key=file_key)
        return {"message": "File deleted"}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Delete failed: {str(e)}")


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
