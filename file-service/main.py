"""
MediMe File Service - AES-256 Encryption + Cloudflare R2 Upload
Handles secure file upload/download with encryption at rest.
"""
import os
import uuid
import base64
import hmac
import hashlib
import json
import logging
from datetime import datetime, timezone

from fastapi import FastAPI, File, Form, HTTPException, Header, Request, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from pydantic import BaseModel
from dotenv import load_dotenv
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
from cryptography.hazmat.primitives import padding
from cryptography.hazmat.backends import default_backend
import boto3
from botocore.config import Config

load_dotenv()

# ── Structured JSON Logging ──

class _JsonFormatter(logging.Formatter):
    """Emit each log record as a single-line JSON object."""

    def format(self, record: logging.LogRecord) -> str:
        entry: dict = {
            "timestamp": datetime.fromtimestamp(record.created, tz=timezone.utc).isoformat(),
            "level": record.levelname,
            "message": record.getMessage(),
            "logger": record.name,
        }
        # Merge any extra fields passed via the `extra` kwarg.
        for key, value in record.__dict__.items():
            if key not in (
                "args", "asctime", "created", "exc_info", "exc_text", "filename",
                "funcName", "id", "levelname", "levelno", "lineno", "module",
                "msecs", "message", "msg", "name", "pathname", "process",
                "processName", "relativeCreated", "stack_info", "taskName", "thread",
                "threadName",
            ):
                entry[key] = value
        if record.exc_info:
            entry["exc_info"] = self.formatException(record.exc_info)
        return json.dumps(entry, default=str)


def _build_logger() -> logging.Logger:
    logger = logging.getLogger("file-service")
    logger.setLevel(logging.INFO)
    if not logger.handlers:
        handler = logging.StreamHandler()
        handler.setFormatter(_JsonFormatter())
        logger.addHandler(handler)
    logger.propagate = False
    return logger


log = _build_logger()

# ── Prometheus metrics (optional — present when prometheus-client is installed) ──
try:
    from prometheus_client import Counter, Histogram, generate_latest, CONTENT_TYPE_LATEST

    _upload_total = Counter("file_service_uploads_total", "Total upload requests")
    _upload_errors = Counter("file_service_upload_errors_total", "Failed upload requests")
    _download_total = Counter("file_service_download_total", "Total download requests")
    _download_errors = Counter("file_service_download_errors_total", "Failed download requests")
    _decrypt_failures = Counter(
        "file_service_decrypt_failures_total",
        "HMAC verification or decryption failures",
    )
    _delete_total = Counter("file_service_delete_total", "Total delete requests")
    _request_latency = Histogram(
        "file_service_request_duration_seconds",
        "Request latency",
        ["endpoint"],
    )
    _PROMETHEUS = True
except ImportError:  # pragma: no cover
    _PROMETHEUS = False

    class _Noop:  # noqa: E302
        def inc(self, *a, **kw): pass
        def labels(self, *a, **kw): return self
        def observe(self, *a, **kw): pass
        def time(self): return _NoopCtx()

    class _NoopCtx:
        def __enter__(self): return self
        def __exit__(self, *a): pass

    _upload_total = _Noop()
    _upload_errors = _Noop()
    _download_total = _Noop()
    _download_errors = _Noop()
    _decrypt_failures = _Noop()
    _delete_total = _Noop()
    _request_latency = _Noop()


# ── App ──

app = FastAPI(title="MediMe File Service", version="2.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=os.getenv("CORS_ORIGINS", "http://backend:3000").split(","),
    allow_methods=["GET", "POST", "DELETE", "OPTIONS"],
    allow_headers=["Content-Type", "X-Internal-Secret"],
)

# ── Config ──

STORAGE_BACKEND = os.getenv("STORAGE_BACKEND", "r2").lower()
LOCAL_STORE_DIR = os.getenv("LOCAL_STORE_DIR", "/tmp/medime-uploads")
BUCKET = os.getenv("R2_BUCKET_NAME", "medime-files")
R2_PUBLIC_URL = os.getenv("R2_PUBLIC_URL", "")
INTERNAL_SECRET = os.getenv("INTERNAL_SECRET", "")

MAX_FILE_SIZE = 50 * 1024 * 1024  # 50 MB hard cap — prevents OOM on large uploads

ALLOWED_EXTENSIONS = {".pdf", ".jpg", ".jpeg", ".png", ".gif", ".dcm", ".txt", ".csv"}

# MIME type → allowed extensions mapping (byte-level detection fallback list)
#
# Clinical justification for .dcm (DICOM — Digital Imaging and Communications in Medicine):
#   DICOM is the ISO 12052 / NEMA PS3 standard for medical imaging files (X-rays, CT, MRI,
#   ultrasound, etc.). MediMe must accept DICOM uploads so healthcare providers can attach
#   diagnostic images to patient records, referrals, and lab results.
#
# python-magic / libmagic DICOM detection notes:
#   • Compliant DICOM Part 10 files start with a 128-byte preamble followed by the 4-byte
#     magic "DICM" at offset 128. libmagic detects these as "application/dicom".
#   • Legacy ACR-NEMA files (pre-Part 10, no preamble) have no recognised magic bytes and
#     are identified as "application/octet-stream" by libmagic. Both mappings are listed
#     below so legacy files are not incorrectly rejected.
#   • Test evidence: see tests/test_roundtrip.py::test_dcm_mime_detection_standard and
#     test_dcm_legacy_octet_stream_accepted.
ALLOWED_MIME_TYPES = {
    "application/pdf": {".pdf"},
    "image/jpeg": {".jpg", ".jpeg"},
    "image/png": {".png"},
    "image/gif": {".gif"},
    # Standard DICOM Part 10 (preamble + "DICM" magic at offset 128)
    "application/dicom": {".dcm"},
    "text/plain": {".txt", ".csv"},
    "text/csv": {".txt", ".csv"},
    # Legacy ACR-NEMA DICOM files (no preamble) fall back to octet-stream detection
    "application/octet-stream": {".dcm"},
}

try:
    import magic as _magic  # python-magic
    _MAGIC_AVAILABLE = True
except ImportError:  # pragma: no cover
    _MAGIC_AVAILABLE = False


def _check_mime(data: bytes, declared_ext: str) -> None:
    """Raise 400 if byte-level MIME is inconsistent with declared extension."""
    if not _MAGIC_AVAILABLE:
        return  # extension check already done before calling this
    mime = _magic.from_buffer(data, mime=True)
    allowed_exts = ALLOWED_MIME_TYPES.get(mime)
    if allowed_exts is None or declared_ext not in allowed_exts:
        raise HTTPException(
            status_code=400,
            detail=f"File content type '{mime}' does not match extension '{declared_ext}'",
        )


# ── Storage Backend ──

class _LocalS3:
    """Minimal local-filesystem stand-in for boto3 s3_client used in tests."""

    def __init__(self, root: str):
        self.root = root
        os.makedirs(self.root, exist_ok=True)

    def _path(self, key: str) -> str:
        if ".." in key.split("/") or key.startswith("/"):
            raise HTTPException(status_code=400, detail="Invalid file_key")
        p = os.path.realpath(os.path.join(self.root, key))
        root_real = os.path.realpath(self.root)
        if not p.startswith(root_real + os.sep) and p != root_real:
            raise HTTPException(status_code=400, detail="Invalid file_key")
        os.makedirs(os.path.dirname(p), exist_ok=True)
        return p

    def put_object(self, Bucket, Key, Body, ContentType=None, Metadata=None):
        with open(self._path(Key), "wb") as f:
            f.write(Body)
        if Metadata:
            with open(self._path(Key) + ".meta", "w") as f:
                f.write(json.dumps(Metadata))

    def get_object(self, Bucket, Key):
        p = self._path(Key)
        if not os.path.exists(p):
            raise HTTPException(status_code=404, detail="Not found")
        with open(p, "rb") as f:
            data = f.read()
        meta: dict = {}
        if os.path.exists(p + ".meta"):
            with open(p + ".meta") as f:
                meta = json.load(f)
        return {"Body": _BytesBody(data), "Metadata": meta}

    def delete_object(self, Bucket, Key):
        p = self._path(Key)
        if os.path.exists(p):
            os.remove(p)
        if os.path.exists(p + ".meta"):
            os.remove(p + ".meta")


class _BytesBody:
    def __init__(self, b: bytes):
        self._b = b

    def read(self) -> bytes:
        return self._b


if STORAGE_BACKEND == "local":
    _local_s3_instance = _LocalS3(LOCAL_STORE_DIR)
else:
    _local_s3_instance = boto3.client(
        "s3",
        endpoint_url=f"https://{os.getenv('R2_ACCOUNT_ID')}.r2.cloudflarestorage.com",
        aws_access_key_id=os.getenv("R2_ACCESS_KEY_ID"),
        aws_secret_access_key=os.getenv("R2_SECRET_ACCESS_KEY"),
        config=Config(signature_version="s3v4"),
        region_name="auto",
    )

# Alias used by some tests that monkeypatch `main.s3_client`.
s3_client = _local_s3_instance

# ── Startup key validation (F-143) ──
# Both keys are required. Zero-byte fallbacks are not allowed — they would encrypt
# patient files with a known-public key, violating HIPAA at-rest requirements.

def _load_hex_key(env_var: str, required_hex_len: int = 64) -> bytes:
    """Read a hex-encoded key from env; raise RuntimeError if absent or malformed."""
    val = os.getenv(env_var, "")
    if len(val) != required_hex_len or not all(c in "0123456789abcdefABCDEF" for c in val):
        raise RuntimeError(
            f"Environment variable {env_var} must be a {required_hex_len}-character hex string. "
            "Set it with: openssl rand -hex 32"
        )
    return bytes.fromhex(val)


MASTER_KEY = _load_hex_key("AES_ENCRYPTION_KEY")

# Separate HMAC key — must differ from AES key in production.
_HMAC_KEY = _load_hex_key("HMAC_KEY")

# Key versioning: ACTIVE_KEY_ID is the key used for new uploads.
# _key_registry maps key-id → raw bytes so downloads can decrypt any previously-uploaded object.
ACTIVE_KEY_ID: str = os.getenv("ENCRYPTION_KEY_ID", "master-v1")
_key_registry: dict[str, bytes] = {ACTIVE_KEY_ID: MASTER_KEY}


def encrypt_file(data: bytes) -> tuple[bytes, bytes]:
    """Encrypt data using AES-256-CBC with PKCS7 padding. Returns (ciphertext, iv)."""
    key = _key_registry[ACTIVE_KEY_ID]
    iv = os.urandom(16)
    padder = padding.PKCS7(128).padder()
    padded = padder.update(data) + padder.finalize()
    cipher = Cipher(algorithms.AES(key), modes.CBC(iv), backend=default_backend())
    encryptor = cipher.encryptor()
    encrypted = encryptor.update(padded) + encryptor.finalize()
    return encrypted, iv


def decrypt_file(encrypted_data: bytes, iv: bytes, key: bytes | None = None) -> bytes:
    """Decrypt AES-256-CBC ciphertext. Uses provided key or falls back to MASTER_KEY."""
    k = key if key is not None else MASTER_KEY
    try:
        cipher = Cipher(algorithms.AES(k), modes.CBC(iv), backend=default_backend())
        decryptor = cipher.decryptor()
        padded = decryptor.update(encrypted_data) + decryptor.finalize()
        unpadder = padding.PKCS7(128).unpadder()
        return unpadder.update(padded) + unpadder.finalize()
    except Exception as exc:
        raise ValueError("decryption failed: wrong key or corrupt data") from exc


def _compute_hmac(data: bytes) -> str:
    """Compute HMAC-SHA256 over ciphertext using _HMAC_KEY. Returns hex digest."""
    return hmac.new(_HMAC_KEY, data, hashlib.sha256).hexdigest()


def _verify_hmac(data: bytes, stored_hex: str) -> bool:
    """Constant-time HMAC verification. Returns True on match."""
    expected = _compute_hmac(data)
    return hmac.compare_digest(expected, stored_hex)


# Public alias for test introspection.
compute_hmac = _compute_hmac


# ── Auth helper ──

def _require_internal_secret(x_internal_secret: str | None) -> None:
    """Reject requests that don't carry the correct internal shared secret.

    Skipped when INTERNAL_SECRET env var is empty (local dev / tests).
    """
    if not INTERNAL_SECRET:
        return
    if not x_internal_secret or not hmac.compare_digest(x_internal_secret, INTERNAL_SECRET):
        raise HTTPException(status_code=401, detail="Missing or invalid X-Internal-Secret")


# ── Pydantic models ──

class UploadRequest(BaseModel):
    file_name: str
    file_data: str  # base64-encoded raw bytes
    user_id: str


class DownloadRequest(BaseModel):
    file_key: str
    # IV is now read from object metadata; this field is kept for backward
    # compatibility but is ignored — the stored IV is always authoritative.
    iv: str | None = None  # deprecated: ignored, stored-metadata IV is authoritative


# ── Endpoints ──

@app.get("/health")
def health():
    return {
        "status": "ok",
        "service": "file-service",
        "timestamp": datetime.now(tz=timezone.utc).isoformat(),
    }


@app.get("/metrics")
def metrics():
    """Prometheus metrics scrape endpoint."""
    if not _PROMETHEUS:
        raise HTTPException(status_code=501, detail="prometheus-client not installed")
    from fastapi.responses import Response
    return Response(content=generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.post("/upload")
async def upload_file(
    req: UploadRequest,
    x_internal_secret: str | None = Header(default=None),
):
    """Validate, encrypt (AES-256-CBC), HMAC-sign, and store file in R2."""
    _require_internal_secret(x_internal_secret)
    _upload_total.inc()

    # Path-traversal guard — split check plus realpath validation to catch encoded variants.
    if "/" in req.file_name or "\\" in req.file_name or ".." in req.file_name:
        raise HTTPException(status_code=400, detail="Invalid file_name")
    if "/" in req.user_id or "\\" in req.user_id or ".." in req.user_id:
        raise HTTPException(status_code=400, detail="Invalid user_id")
    _candidate = os.path.realpath(os.path.join(LOCAL_STORE_DIR, req.user_id, req.file_name))
    _store_real = os.path.realpath(LOCAL_STORE_DIR)
    if not _candidate.startswith(_store_real + os.sep):
        raise HTTPException(status_code=400, detail="Invalid file_name")

    ext = os.path.splitext(req.file_name)[1].lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(status_code=400, detail="File type not allowed")

    try:
        raw_data = base64.b64decode(req.file_data)
    except Exception:
        raise HTTPException(status_code=400, detail="file_data is not valid base64")

    if len(raw_data) > MAX_FILE_SIZE:
        raise HTTPException(status_code=413, detail="File exceeds maximum allowed size")

    # Byte-level MIME validation (no-op when python-magic is absent).
    _check_mime(raw_data, ext)

    try:
        encrypted_data, iv = encrypt_file(raw_data)
        mac_hex = compute_hmac(encrypted_data)

        file_key = f"{req.user_id}/{uuid.uuid4().hex}{ext}.enc"

        s3_client.put_object(
            Bucket=BUCKET,
            Key=file_key,
            Body=encrypted_data,
            ContentType="application/octet-stream",
            Metadata={
                "original-name": req.file_name,
                "iv": base64.b64encode(iv).decode(),
                "hmac-sha256": mac_hex,
                "encrypted": "aes-256-cbc",
                "uploaded-by": req.user_id,
                "key-id": ACTIVE_KEY_ID,
            },
        )

        file_url = f"{R2_PUBLIC_URL}/{file_key}" if R2_PUBLIC_URL else file_key

        log.info(
            "upload_ok",
            extra={
                "endpoint": "upload",
                "file_key": file_key,
                "user_id": req.user_id,
                "size_bytes": len(raw_data),
                "ext": ext,
            },
        )

        return {
            "file_url": file_url,
            "file_key": file_key,
            "encryption_key_id": ACTIVE_KEY_ID,
            "iv": base64.b64encode(iv).decode(),
            "original_name": req.file_name,
            "size_bytes": len(raw_data),
        }

    except HTTPException:
        raise
    except Exception as exc:
        _upload_errors.inc()
        log.error(
            "upload_error",
            extra={"endpoint": "upload", "user_id": req.user_id, "error": str(exc)},
        )
        raise HTTPException(status_code=500, detail="Upload failed")


@app.post("/upload/stream")
async def upload_file_stream(
    file: UploadFile,
    user_id: str = Form(...),
    x_internal_secret: str | None = Header(default=None),
):
    """Multipart form upload — same crypto as /upload, no base64 overhead.

    INTERNAL/ADMIN-ONLY: guarded by X-Internal-Secret. No production backend
    caller invokes this endpoint directly; reserved for internal/admin tooling.
    """
    _require_internal_secret(x_internal_secret)
    _upload_total.inc()

    if "/" in user_id or "\\" in user_id or ".." in user_id:
        raise HTTPException(status_code=400, detail="Invalid user_id")

    ext = os.path.splitext(file.filename or "")[1].lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(status_code=400, detail="File type not allowed")

    raw_data = await file.read()

    if len(raw_data) > MAX_FILE_SIZE:
        raise HTTPException(status_code=413, detail="File exceeds maximum allowed size")

    _check_mime(raw_data, ext)

    try:
        encrypted_data, iv = encrypt_file(raw_data)
        mac_hex = compute_hmac(encrypted_data)

        file_key = f"{user_id}/{uuid.uuid4().hex}{ext}.enc"

        s3_client.put_object(
            Bucket=BUCKET,
            Key=file_key,
            Body=encrypted_data,
            ContentType="application/octet-stream",
            Metadata={
                "original-name": file.filename or "file",
                "iv": base64.b64encode(iv).decode(),
                "hmac-sha256": mac_hex,
                "encrypted": "aes-256-cbc",
                "uploaded-by": user_id,
                "key-id": ACTIVE_KEY_ID,
            },
        )

        file_url = f"{R2_PUBLIC_URL}/{file_key}" if R2_PUBLIC_URL else file_key

        log.info(
            "upload_stream_ok",
            extra={
                "endpoint": "upload/stream",
                "file_key": file_key,
                "user_id": user_id,
                "size_bytes": len(raw_data),
                "ext": ext,
            },
        )

        return {
            "file_url": file_url,
            "file_key": file_key,
            "encryption_key_id": ACTIVE_KEY_ID,
            "iv": base64.b64encode(iv).decode(),
            "original_name": file.filename or "file",
            "size_bytes": len(raw_data),
        }

    except HTTPException:
        raise
    except Exception as exc:
        _upload_errors.inc()
        log.error(
            "upload_stream_error",
            extra={"endpoint": "upload/stream", "user_id": user_id, "error": str(exc)},
        )
        raise HTTPException(status_code=500, detail="Upload failed")


@app.post("/download")
async def download_file(
    req: DownloadRequest,
    x_internal_secret: str | None = Header(default=None),
):
    """Fetch from R2, verify HMAC, decrypt and return plaintext.

    INTERNAL/ADMIN-ONLY: guarded by X-Internal-Secret. No production backend
    caller invokes this endpoint directly; reserved for internal/admin tooling.
    """
    _require_internal_secret(x_internal_secret)
    _download_total.inc()

    # Path-traversal guard (matches delete_file).
    if ".." in req.file_key.split("/") or req.file_key.startswith("/"):
        raise HTTPException(status_code=400, detail="Invalid file_key")

    try:
        response = s3_client.get_object(Bucket=BUCKET, Key=req.file_key)
    except HTTPException:
        raise
    except Exception as exc:
        _download_errors.inc()
        log.error(
            "download_fetch_error",
            extra={"endpoint": "download", "file_key": req.file_key, "error": str(exc)},
        )
        raise HTTPException(status_code=500, detail="Download failed")

    encrypted_data = response["Body"].read()
    metadata: dict = response.get("Metadata", {})

    # ── HMAC-SHA256 integrity verification ──
    stored_mac = metadata.get("hmac-sha256", "")
    if stored_mac:
        if not _verify_hmac(encrypted_data, stored_mac):
            _decrypt_failures.inc()
            log.warning(
                "hmac_mismatch",
                extra={"endpoint": "download", "file_key": req.file_key},
            )
            raise HTTPException(status_code=422, detail="File integrity check failed")
    else:
        # Legacy-compat: objects uploaded before HMAC was introduced have no tag.
        # We log a warning and continue rather than rejecting, so old files remain
        # accessible. New uploads always include HMAC (see /upload and /upload/stream).
        log.warning(
            "hmac_missing",
            extra={"endpoint": "download", "file_key": req.file_key},
        )

    # ── IV: always use the authoritative value stored in object metadata ──
    stored_iv_b64 = metadata.get("iv", "")
    if not stored_iv_b64:
        _download_errors.inc()
        raise HTTPException(status_code=422, detail="IV missing from object metadata")
    try:
        iv = base64.b64decode(stored_iv_b64)
    except Exception:
        _download_errors.inc()
        raise HTTPException(status_code=422, detail="Corrupt IV in object metadata")

    # ── Key versioning: look up the per-object key from registry ──
    key_id = metadata.get("key-id", "master-v1")
    if key_id not in _key_registry:
        _decrypt_failures.inc()
        # Log key_id server-side only — never expose naming scheme to callers.
        log.warning(
            "unknown_key_id",
            extra={"endpoint": "download", "key_id": key_id},
        )
        raise HTTPException(status_code=422, detail="File cannot be decrypted: encryption key unavailable")
    dec_key = _key_registry[key_id]

    try:
        decrypted_data = decrypt_file(encrypted_data, iv, dec_key)
    except Exception as exc:
        _decrypt_failures.inc()
        log.error(
            "decrypt_error",
            extra={"endpoint": "download", "file_key": req.file_key, "error": str(exc)},
        )
        raise HTTPException(status_code=422, detail="Decryption failed")

    log.info(
        "download_ok",
        extra={
            "endpoint": "download",
            "file_key": req.file_key,
            "size_bytes": len(decrypted_data),
        },
    )

    return {
        "file_data": base64.b64encode(decrypted_data).decode(),
        "original_name": metadata.get("original-name", "file"),
        "size_bytes": len(decrypted_data),
    }


@app.delete("/delete/{file_key:path}")
async def delete_file(
    file_key: str,
    x_internal_secret: str | None = Header(default=None),
):
    """Delete file from R2.

    INTERNAL/ADMIN-ONLY: guarded by X-Internal-Secret. No production backend
    caller invokes this endpoint directly; reserved for internal/admin tooling.
    """
    _require_internal_secret(x_internal_secret)
    _delete_total.inc()

    # Path-traversal guard.
    if ".." in file_key.split("/") or file_key.startswith("/"):
        raise HTTPException(status_code=400, detail="Invalid file_key")

    try:
        s3_client.delete_object(Bucket=BUCKET, Key=file_key)
    except HTTPException:
        raise
    except Exception as exc:
        log.error(
            "delete_error",
            extra={"endpoint": "delete", "file_key": file_key, "error": str(exc)},
        )
        raise HTTPException(status_code=500, detail="Delete failed")

    log.info("delete_ok", extra={"endpoint": "delete", "file_key": file_key})
    return {"message": "File deleted"}


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
