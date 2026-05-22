"""Unit tests for scripts/rotate_keys.py.

Run with:
    pytest scripts/tests/test_rotate_keys.py -v

No live R2 credentials required — the S3 client is fully mocked via
unittest.mock so tests work in any CI environment.
"""

import base64
import hashlib
import hmac
import importlib.util
import os
import sys
import types
import unittest
from unittest.mock import MagicMock, patch

from cryptography.hazmat.primitives import padding
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes

# ---------------------------------------------------------------------------
# Load the module under test without executing __main__
# ---------------------------------------------------------------------------

_SCRIPT = os.path.join(os.path.dirname(__file__), "..", "rotate_keys.py")
_SCRIPT = os.path.abspath(_SCRIPT)

spec = importlib.util.spec_from_file_location("rotate_keys", _SCRIPT)
rotate_keys = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rotate_keys)  # type: ignore[union-attr]

# Pull helpers into local scope for readability
_decrypt = rotate_keys._decrypt
_encrypt = rotate_keys._encrypt
_compute_hmac = rotate_keys._compute_hmac
rotate_object = rotate_keys.rotate_object

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def _make_key(seed: int = 0) -> bytes:
    """Return a deterministic 32-byte AES key."""
    return bytes([seed % 256] * 32)


def _raw_encrypt(plaintext: bytes, key: bytes) -> tuple[bytes, bytes]:
    """Encrypt using the same AES-256-CBC + PKCS7 scheme as the script."""
    iv = os.urandom(16)
    padder = padding.PKCS7(128).padder()
    padded = padder.update(plaintext) + padder.finalize()
    cipher = Cipher(algorithms.AES(key), modes.CBC(iv))
    enc = cipher.encryptor()
    ct = enc.update(padded) + enc.finalize()
    return ct, iv


# ---------------------------------------------------------------------------
# Test 1 — Successful round-trip rotation
# ---------------------------------------------------------------------------

class TestSuccessfulRotation(unittest.TestCase):
    def test_rotate_object_re_encrypts_with_new_key(self):
        """rotate_object must decrypt with old_key and re-encrypt with new_key.

        We verify by decrypting the put_object body ourselves with new_key and
        confirming the plaintext matches the original.
        """
        old_key = _make_key(1)
        new_key = _make_key(2)
        hmac_key = _make_key(3)
        plaintext = b"DICOM patient record payload"

        old_ct, old_iv = _raw_encrypt(plaintext, old_key)

        # Build a mock S3 client whose get_object returns the old ciphertext.
        body_mock = MagicMock()
        body_mock.read.return_value = old_ct

        s3 = MagicMock()
        s3.get_object.return_value = {
            "Body": body_mock,
            "Metadata": {"iv": base64.b64encode(old_iv).decode()},
        }

        rotate_object(s3, "test-bucket", "patient/scan.dcm", old_key, new_key, hmac_key)

        # Grab what was written back
        put_call = s3.put_object.call_args
        self.assertIsNotNone(put_call, "put_object should have been called")

        new_ct = put_call.kwargs["Body"]
        new_iv_b64 = put_call.kwargs["Metadata"]["iv"]
        new_iv = base64.b64decode(new_iv_b64)

        recovered = _decrypt(new_ct, new_iv, new_key)
        self.assertEqual(recovered, plaintext)

    def test_rotate_object_writes_correct_hmac(self):
        """The HMAC stored in metadata must match the new ciphertext + hmac_key."""
        old_key = _make_key(4)
        new_key = _make_key(5)
        hmac_key = _make_key(6)
        plaintext = b"Lab result binary"

        old_ct, old_iv = _raw_encrypt(plaintext, old_key)

        body_mock = MagicMock()
        body_mock.read.return_value = old_ct

        s3 = MagicMock()
        s3.get_object.return_value = {
            "Body": body_mock,
            "Metadata": {"iv": base64.b64encode(old_iv).decode()},
        }

        rotate_object(s3, "test-bucket", "lab/result.pdf", old_key, new_key, hmac_key)

        put_call = s3.put_object.call_args
        new_ct = put_call.kwargs["Body"]
        stored_mac = put_call.kwargs["Metadata"]["hmac-sha256"]
        expected_mac = _compute_hmac(new_ct, hmac_key)

        self.assertEqual(stored_mac, expected_mac)


# ---------------------------------------------------------------------------
# Test 2 — Error handling on bad (wrong) decryption key
# ---------------------------------------------------------------------------

class TestBadKeyErrorHandling(unittest.TestCase):
    def test_rotate_object_raises_on_wrong_old_key(self):
        """Passing a wrong old_key must raise (PKCS7 unpadding fails on garbage).

        The caller (the __main__ loop) catches this and increments the error
        counter without crashing the whole run.
        """
        real_key = _make_key(7)
        wrong_key = _make_key(8)  # different — decryption will produce garbage
        new_key = _make_key(9)
        hmac_key = _make_key(10)

        ct, iv = _raw_encrypt(b"sensitive data", real_key)

        body_mock = MagicMock()
        body_mock.read.return_value = ct

        s3 = MagicMock()
        s3.get_object.return_value = {
            "Body": body_mock,
            "Metadata": {"iv": base64.b64encode(iv).decode()},
        }

        with self.assertRaises(Exception):
            rotate_object(s3, "test-bucket", "any/key", wrong_key, new_key, hmac_key)


# ---------------------------------------------------------------------------
# Test 3 — Idempotent re-run (already rotated objects)
# ---------------------------------------------------------------------------

class TestIdempotentRerun(unittest.TestCase):
    def test_rerunning_rotation_with_new_key_as_old_produces_same_plaintext(self):
        """Simulates running the rotation twice.

        First pass: old_key → new_key.
        Second pass: new_key used as old_key → new_key2.
        Plaintext must survive both transformations.
        """
        old_key = _make_key(11)
        new_key = _make_key(12)
        new_key2 = _make_key(13)
        hmac_key = _make_key(14)
        plaintext = b"X-Ray image bytes"

        # --- First rotation ---
        ct1, iv1 = _raw_encrypt(plaintext, old_key)

        body1 = MagicMock()
        body1.read.return_value = ct1
        s3 = MagicMock()
        s3.get_object.return_value = {
            "Body": body1,
            "Metadata": {"iv": base64.b64encode(iv1).decode()},
        }

        rotate_object(s3, "b", "obj", old_key, new_key, hmac_key)
        put1 = s3.put_object.call_args
        ct2 = put1.kwargs["Body"]
        iv2 = base64.b64decode(put1.kwargs["Metadata"]["iv"])

        # --- Second rotation (idempotent re-run with next key pair) ---
        body2 = MagicMock()
        body2.read.return_value = ct2
        s3.get_object.return_value = {
            "Body": body2,
            "Metadata": {"iv": base64.b64encode(iv2).decode()},
        }

        rotate_object(s3, "b", "obj", new_key, new_key2, hmac_key)
        put2 = s3.put_object.call_args
        ct3 = put2.kwargs["Body"]
        iv3 = base64.b64decode(put2.kwargs["Metadata"]["iv"])

        recovered = _decrypt(ct3, iv3, new_key2)
        self.assertEqual(recovered, plaintext)

    def test_iv_is_unique_across_two_encryptions_of_same_plaintext(self):
        """Each _encrypt call must produce a fresh random IV (not deterministic)."""
        key = _make_key(15)
        pt = b"same plaintext"

        ct1, iv1 = _encrypt(pt, key)
        ct2, iv2 = _encrypt(pt, key)

        # IVs must differ (random) — probability of collision is 1/2^128
        self.assertNotEqual(iv1, iv2)


# ---------------------------------------------------------------------------
# Test 4 — _compute_hmac correctness
# ---------------------------------------------------------------------------

class TestComputeHmac(unittest.TestCase):
    def test_hmac_matches_stdlib(self):
        """_compute_hmac output must equal stdlib hmac.new reference."""
        key = _make_key(16)
        data = b"arbitrary ciphertext bytes"
        expected = hmac.new(key, data, hashlib.sha256).hexdigest()
        self.assertEqual(_compute_hmac(data, key), expected)


if __name__ == "__main__":
    unittest.main()
