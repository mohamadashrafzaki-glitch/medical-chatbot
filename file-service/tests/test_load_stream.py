"""
Load test: POST /upload/stream
Verifies memory stays bounded under concurrent multipart uploads.

Two assertions:
  1. Peak heap during CONCURRENCY parallel uploads ≤ MAX_MEMORY_MULTIPLIER × (n × payload).
  2. A second identical batch does not grow peak heap ≥20% vs the first (no persistent leak).
"""
import gc
import os
import threading
import tracemalloc

os.environ.setdefault("STORAGE_BACKEND", "local")
os.environ.setdefault("AES_ENCRYPTION_KEY", "ab" * 32)
os.environ.setdefault("HMAC_KEY", "cd" * 32)
os.environ.setdefault("FILE_SERVICE_SECRET", "")

from fastapi.testclient import TestClient  # noqa: E402
import main  # noqa: E402
from main import app  # noqa: E402

client = TestClient(app)

# 256 KB per upload: large enough to expose unbounded buffering, fast enough for CI.
_PAYLOAD = b"M" * (256 * 1024)

# Number of simultaneous uploads.
CONCURRENCY = 10

# Maximum allowed peak heap allocation per upload slot.
# Per upload: raw(256 KB) + ciphertext(256 KB) + PKCS7 padding(<16 B) +
# base64 IV/metadata(tiny) + Python object overhead + ASGI framework buffering.
# 16× raw is generous headroom so the test never flaps on slow CI machines.
MAX_MEMORY_MULTIPLIER = 16


def _upload_one(results: list, idx: int) -> None:
    try:
        r = client.post(
            "/upload/stream",
            files={"file": ("load.txt", _PAYLOAD, "text/plain")},
            data={"user_id": f"load-{idx}"},
        )
        results[idx] = r.status_code
    except Exception as exc:
        results[idx] = repr(exc)


def _run_batch() -> tuple[int, list]:
    """Fire CONCURRENCY uploads in parallel; return (tracemalloc peak bytes, results list)."""
    results = [None] * CONCURRENCY
    threads = [
        threading.Thread(target=_upload_one, args=(results, i))
        for i in range(CONCURRENCY)
    ]
    gc.collect()
    tracemalloc.start()
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    _, peak = tracemalloc.get_traced_memory()
    tracemalloc.stop()
    return peak, results


def test_stream_upload_memory_bounded(tmp_path, monkeypatch):
    """Peak heap during CONCURRENCY concurrent uploads must stay within budget."""
    monkeypatch.setenv("LOCAL_STORE_DIR", str(tmp_path))
    monkeypatch.setattr(main, "s3_client", main._LocalS3(str(tmp_path)))

    # Warm up to prime module-level caches before measuring.
    warmup = client.post(
        "/upload/stream",
        files={"file": ("warmup.txt", b"warm", "text/plain")},
        data={"user_id": "warmup"},
    )
    assert warmup.status_code == 200

    peak, results = _run_batch()

    for i, status in enumerate(results):
        assert status == 200, f"Upload {i} failed: {status}"

    budget = MAX_MEMORY_MULTIPLIER * CONCURRENCY * len(_PAYLOAD)
    assert peak <= budget, (
        f"Peak heap {peak / 1024:.0f} KB exceeds budget {budget / 1024:.0f} KB "
        f"({CONCURRENCY} concurrent × {len(_PAYLOAD) // 1024} KB, {MAX_MEMORY_MULTIPLIER}× multiplier)"
    )


def test_stream_upload_no_persistent_leak(tmp_path, monkeypatch):
    """Second batch must not grow peak heap ≥20% vs first — no cross-request leak."""
    monkeypatch.setenv("LOCAL_STORE_DIR", str(tmp_path))
    monkeypatch.setattr(main, "s3_client", main._LocalS3(str(tmp_path)))

    peak1, results1 = _run_batch()
    for i, status in enumerate(results1):
        assert status == 200, f"Batch-1 upload {i} failed: {status}"

    gc.collect()

    peak2, results2 = _run_batch()
    for i, status in enumerate(results2):
        assert status == 200, f"Batch-2 upload {i} failed: {status}"

    assert peak2 <= peak1 * 1.20, (
        f"Memory grew across batches: "
        f"batch1={peak1 / 1024:.0f} KB, batch2={peak2 / 1024:.0f} KB — "
        "possible persistent allocation or leak"
    )
