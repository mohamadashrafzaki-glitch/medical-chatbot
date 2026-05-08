"""
MediMe File Service - AES-256 Encryption + Cloudflare R2 Upload
Handles secure file upload/download with encryption at rest.
"""
import os
import uuid
import base64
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
    allow_origins=os.getenv("CORS_ORIGINS", "http://localhost:3000").split(","),
    allow_methods=["*"],
    allow_headers=["*"],
)

# ── R2 Client (S3-compatible) ──
s3_client = boto3.client(
    "s3",
    endpoint_url=f"https://{os.getenv('R2_ACCOUNT_ID')}.r2.cloudflarestorage.com",
    aws_access_key_id=os.getenv("R2_ACCESS_KEY_ID"),
    aws_secret_access_key=os.getenv("R2_SECRET_ACCESS_KEY"),
    config=Config(signature_version="s3v4"),
    region_name="auto",
)
BUCKET = os.getenv("R2_BUCKET_NAME", "medime-files")
R2_PUBLIC_URL = os.getenv("R2_PUBLIC_URL", "")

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
    try:
        # Decode base64 file data
        raw_data = base64.b64decode(req.file_data)

        # Encrypt
        encrypted_data, iv = encrypt_file(raw_data)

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

        # Get IV
        iv = base64.b64decode(req.iv)

        # Decrypt
        decrypted_data = decrypt_file(encrypted_data, iv)

        return {
            "file_data": base64.b64encode(decrypted_data).decode(),
            "original_name": response.get("Metadata", {}).get("original-name", "file"),
            "size_bytes": len(decrypted_data),
        }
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
