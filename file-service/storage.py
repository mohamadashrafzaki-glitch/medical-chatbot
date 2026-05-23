"""Storage backend abstraction: local filesystem (_LocalS3) and Cloudflare R2."""
import json
import os

from fastapi import HTTPException


class _BytesBody:
    def __init__(self, b: bytes):
        self._b = b

    def read(self) -> bytes:
        return self._b


class _LocalS3:
    """Filesystem stand-in for boto3 s3_client; used in tests and local dev."""

    def __init__(self, root: str):
        self.root = root
        os.makedirs(self.root, exist_ok=True)

    def _path(self, key: str) -> str:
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


def create_storage_client(backend: str, local_dir: str):
    """Return an S3-compatible client based on STORAGE_BACKEND env."""
    if backend == "local":
        return _LocalS3(local_dir)
    import boto3
    from botocore.config import Config
    return boto3.client(
        "s3",
        endpoint_url=f"https://{os.getenv('R2_ACCOUNT_ID')}.r2.cloudflarestorage.com",
        aws_access_key_id=os.getenv("R2_ACCESS_KEY_ID"),
        aws_secret_access_key=os.getenv("R2_SECRET_ACCESS_KEY"),
        config=Config(signature_version="s3v4"),
        region_name="auto",
    )
