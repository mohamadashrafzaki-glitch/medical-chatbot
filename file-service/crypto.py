"""AES-256-CBC encryption/decryption and HMAC-SHA256 integrity helpers."""
import hashlib
import hmac
import os

from cryptography.hazmat.backends import default_backend
from cryptography.hazmat.primitives import padding
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes

MASTER_KEY = bytes.fromhex(os.getenv("AES_ENCRYPTION_KEY", "0" * 64))
HMAC_KEY = bytes.fromhex(os.getenv("HMAC_KEY") or os.getenv("AES_ENCRYPTION_KEY", "0" * 64))


def encrypt_file(data: bytes) -> tuple[bytes, bytes]:
    """Encrypt data with AES-256-CBC + PKCS7 padding. Returns (ciphertext, iv)."""
    iv = os.urandom(16)
    padder = padding.PKCS7(128).padder()
    padded = padder.update(data) + padder.finalize()
    cipher = Cipher(algorithms.AES(MASTER_KEY), modes.CBC(iv), backend=default_backend())
    encryptor = cipher.encryptor()
    encrypted = encryptor.update(padded) + encryptor.finalize()
    return encrypted, iv


def decrypt_file(encrypted_data: bytes, iv: bytes) -> bytes:
    """Decrypt AES-256-CBC ciphertext."""
    cipher = Cipher(algorithms.AES(MASTER_KEY), modes.CBC(iv), backend=default_backend())
    decryptor = cipher.decryptor()
    padded = decryptor.update(encrypted_data) + decryptor.finalize()
    unpadder = padding.PKCS7(128).unpadder()
    return unpadder.update(padded) + unpadder.finalize()


def compute_hmac(data: bytes) -> str:
    """HMAC-SHA256 over data using HMAC_KEY. Returns hex digest."""
    return hmac.new(HMAC_KEY, data, hashlib.sha256).hexdigest()


def verify_hmac(data: bytes, stored_hex: str) -> bool:
    """Constant-time HMAC verification."""
    expected = compute_hmac(data)
    return hmac.compare_digest(expected, stored_hex)
