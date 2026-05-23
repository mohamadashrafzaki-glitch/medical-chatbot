"""
MediMe File Service - AES-256 Encryption + Cloudflare R2 Upload
Handles secure file upload/download with encryption at rest.
"""
import base64
import hmac
import json
import logging
import os
import uuid
from datetime import datetime, timezone

from dotenv import load_dotenv
from fastapi import FastAPI, File, Form, Header, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

from crypto import compute_hmac, decrypt_file, encrypt_file, verify_hmac
from storage import _LocalS3, create_storage_client

load_dotenv()

# Re-export for test imports: from main import encrypt_file, decrypt_file, compute_hmac
__all__ = ["app", "encrypt_file", "decrypt_file", "compute_hmac", "_LocalS3"]

# ── Structured JSON Logging ──

class _JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        entry: dict = {
            "timestamp": datetime.fromtimestamp(record.created, tz=timezone.utc).isoformat(),
            "level": record.levelname,
            "message": record.getMessage(),
            "logger": record.name,
        }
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

# ── Prometheus metrics (optional) ──
try:
    from prometheus_client import Counter, Histogram, generate_latest, CONTENT_TYPE_LATEST

    # Names without _total — prometheus_client appends it automatically for Counters.
    _upload_total = Counter("file_service_uploads", "Total upload requests")
    _upload_errors = Counter("file_service_upload_errors", "Failed upload requests")
    _download_total = Counter("file_service_downloads", "Total download requests")
    _download_errors = Counter("file_service_download_errors", "Failed download requests")
    _decrypt_failures = Counter(
        "file_service_decrypt_failures",
        "HMAC verification or decryption failures",
    )
    _delete_total = Counter("file_service_deletes", "Total delete requests")
    _request_latency = Histogram(
        "file_service_request_duration_seconds",
        "Request latency",
        ["endpoint"],
    )
    _PROMETHEUS = True
except ImportError:  # pragma: no cover
    _PROMETHEUS = False

    class _Noop:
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
    allow_methods=["*"],
    allow_headers=["*"],
)

# ── Config ──

STORAGE_BACKEND = os.getenv("STORAGE_BACKEND", "r2").lower()
LOCAL_STORE_DIR = os.getenv("LOCAL_STORE_DIR", "/tmp/medime-uploads")
BUCKET = os.getenv("R2_BUCKET_NAME", "medime-files")
R2_PUBLIC_URL = os.getenv("R2_PUBLIC_URL", "")
# Support FILE_SERVICE_SECRET (canonical) and INTERNAL_SECRET (legacy alias).
INTERNAL_SECRET = os.getenv("FILE_SERVICE_SECRET", os.getenv("INTERNAL_SECRET", ""))

ALLOWED_EXTENSIONS = {".pdf", ".jpg", ".jpeg", ".png", ".gif", ".dcm", ".txt", ".csv"}

ALLOWED_MIME_TYPES = {
    "application/pdf": {".pdf"},
    "image/jpeg": {".jpg", ".jpeg"},
    "image/png": {".png"},
    "image/gif": {".gif"},
    "application/dicom": {".dcm"},
    "text/plain": {".txt", ".csv"},
    "text/csv": {".csv"},
    "application/octet-stream": {".dcm"},
}

try:
    import magic as _magic
    _MAGIC_AVAILABLE = True
except ImportError:  # pragma: no cover
    _MAGIC_AVAILABLE = False


def _check_mime(data: bytes, declared_ext: str) -> None:
    if not _MAGIC_AVAILABLE:
        return
    mime = _magic.from_buffer(data, mime=True)
    allowed_exts = ALLOWED_MIME_TYPES.get(mime)
    if allowed_exts is None or declared_ext not in allowed_exts:
        raise HTTPException(
            status_code=400,
            detail=f"File content type '{mime}' does not match extension '{declared_ext}'",
        )


# ── Storage client — module-level so tests can monkeypatch via main._local_s3_instance ──

_local_s3_instance = create_storage_client(STORAGE_BACKEND, LOCAL_STORE_DIR)


# ── Auth helper ──

def _require_internal_secret(x_internal_secret: str | None) -> None:
    """Reject requests missing the internal shared secret. No-op when secret is empty."""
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
    iv: str | None = None  # ignored — IV is read from object metadata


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
    if not _PROMETHEUS:
        raise HTTPException(status_code=501, detail="prometheus-client not installed")
    from prometheus_client import generate_latest, CONTENT_TYPE_LATEST  # noqa: F811
    from fastapi.responses import Response
    return Response(content=generate_latest(), media_type=CONTENT_TYPE_LATEST)


def _do_upload(raw_data: bytes, file_name: str, user_id: str) -> dict:
    """Shared upload logic: encrypt, HMAC-sign, store. Returns response dict."""
    ext = os.path.splitext(file_name)[1].lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(status_code=400, detail="File type not allowed")

    _check_mime(raw_data, ext)

    encrypted_data, iv = encrypt_file(raw_data)
    mac_hex = compute_hmac(encrypted_data)

    file_key = f"{user_id}/{uuid.uuid4().hex}{ext}.enc"

    _local_s3_instance.put_object(
        Bucket=BUCKET,
        Key=file_key,
        Body=encrypted_data,
        ContentType="application/octet-stream",
        Metadata={
            "original-name": file_name,
            "iv": base64.b64encode(iv).decode(),
            "hmac-sha256": mac_hex,
            "encrypted": "aes-256-cbc",
            "uploaded-by": user_id,
        },
    )

    file_url = f"{R2_PUBLIC_URL}/{file_key}" if R2_PUBLIC_URL else file_key

    log.info(
        "upload_ok",
        extra={
            "endpoint": "upload",
            "file_key": file_key,
            "user_id": user_id,
            "size_bytes": len(raw_data),
            "ext": ext,
        },
    )

    return {
        "file_url": file_url,
        "file_key": file_key,
        "encryption_key_id": "master-v1",
        "iv": base64.b64encode(iv).decode(),
        "original_name": file_name,
        "size_bytes": len(raw_data),
    }


@app.post("/upload")
async def upload_file(
    req: UploadRequest,
    x_internal_secret: str | None = Header(default=None),
):
    """Validate, encrypt (AES-256-CBC), HMAC-sign, and store file."""
    _require_internal_secret(x_internal_secret)
    _upload_total.inc()

    if "/" in req.file_name or "\\" in req.file_name or ".." in req.file_name:
        raise HTTPException(status_code=400, detail="Invalid file_name")
    if "/" in req.user_id or "\\" in req.user_id or ".." in req.user_id:
        raise HTTPException(status_code=400, detail="Invalid user_id")

    try:
        raw_data = base64.b64decode(req.file_data)
    except Exception:
        raise HTTPException(status_code=400, detail="file_data is not valid base64")

    try:
        return _do_upload(raw_data, req.file_name, req.user_id)
    except HTTPException:
        raise
    except Exception as exc:
        _upload_errors.inc()
        log.error("upload_error", extra={"endpoint": "upload", "user_id": req.user_id, "error": str(exc)})
        raise HTTPException(status_code=500, detail="Upload failed")


@app.post("/upload/stream")
async def upload_file_stream(
    file: UploadFile = File(...),
    user_id: str = Form(...),
    x_internal_secret: str | None = Header(default=None),
):
    """Multipart upload — same crypto as /upload, no base64 overhead."""
    _require_internal_secret(x_internal_secret)
    _upload_total.inc()

    if "/" in user_id or "\\" in user_id or ".." in user_id:
        raise HTTPException(status_code=400, detail="Invalid user_id")

    file_name = file.filename or "upload"
    if "/" in file_name or "\\" in file_name or ".." in file_name:
        raise HTTPException(status_code=400, detail="Invalid file_name")

    try:
        raw_data = await file.read()
        return _do_upload(raw_data, file_name, user_id)
    except HTTPException:
        raise
    except Exception as exc:
        _upload_errors.inc()
        log.error("upload_error", extra={"endpoint": "upload/stream", "user_id": user_id, "error": str(exc)})
        raise HTTPException(status_code=500, detail="Upload failed")


@app.post("/download")
async def download_file(
    req: DownloadRequest,
    x_internal_secret: str | None = Header(default=None),
):
    """Fetch from storage, verify HMAC, decrypt and return plaintext."""
    _require_internal_secret(x_internal_secret)
    _download_total.inc()

    try:
        response = _local_s3_instance.get_object(Bucket=BUCKET, Key=req.file_key)
    except HTTPException:
        raise
    except Exception as exc:
        _download_errors.inc()
        log.error("download_fetch_error", extra={"endpoint": "download", "file_key": req.file_key, "error": str(exc)})
        raise HTTPException(status_code=500, detail="Download failed")

    encrypted_data = response["Body"].read()
    metadata: dict = response.get("Metadata", {})

    stored_mac = metadata.get("hmac-sha256", "")
    if stored_mac:
        if not verify_hmac(encrypted_data, stored_mac):
            _decrypt_failures.inc()
            log.warning("hmac_mismatch", extra={"endpoint": "download", "file_key": req.file_key})
            raise HTTPException(status_code=422, detail="File integrity check failed")
    else:
        log.warning("hmac_missing", extra={"endpoint": "download", "file_key": req.file_key})

    stored_iv_b64 = metadata.get("iv", "")
    if not stored_iv_b64:
        _download_errors.inc()
        raise HTTPException(status_code=422, detail="IV missing from object metadata")
    try:
        iv = base64.b64decode(stored_iv_b64)
    except Exception:
        _download_errors.inc()
        raise HTTPException(status_code=422, detail="Corrupt IV in object metadata")

    try:
        decrypted_data = decrypt_file(encrypted_data, iv)
    except Exception as exc:
        _decrypt_failures.inc()
        log.error("decrypt_error", extra={"endpoint": "download", "file_key": req.file_key, "error": str(exc)})
        raise HTTPException(status_code=422, detail="Decryption failed")

    log.info("download_ok", extra={"endpoint": "download", "file_key": req.file_key, "size_bytes": len(decrypted_data)})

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
    """Delete file from storage."""
    _require_internal_secret(x_internal_secret)
    _delete_total.inc()

    if ".." in file_key.split("/") or file_key.startswith("/"):
        raise HTTPException(status_code=400, detail="Invalid file_key")

    try:
        _local_s3_instance.delete_object(Bucket=BUCKET, Key=file_key)
    except HTTPException:
        raise
    except Exception as exc:
        log.error("delete_error", extra={"endpoint": "delete", "file_key": file_key, "error": str(exc)})
        raise HTTPException(status_code=500, detail="Delete failed")

    log.info("delete_ok", extra={"endpoint": "delete", "file_key": file_key})
    return {"message": "File deleted"}


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
