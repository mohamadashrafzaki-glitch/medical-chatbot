// AES-256-CBC verification on /upload.
//
// Strategy: file-service is started with STORAGE_BACKEND=local (we add this
// switch in main.py). Files are written to /tmp/medime-uploads. After upload,
// we read the raw bytes off disk and:
//   1. Confirm they are NOT equal to plaintext
//   2. Confirm length is plaintext length rounded UP to a 16-byte block (CBC + PKCS7)
//   3. Decrypt using AES_ENCRYPTION_KEY + IV from response → equals plaintext
//
// If running against real R2, this test is skipped automatically (STORAGE_BACKEND!='local').

const request = require('supertest');
const crypto = require('crypto');
const { execSync } = require('child_process');

const FILE_SERVICE = process.env.FILE_SERVICE_URL || 'http://localhost:8000';
const TEST_CONTAINER = process.env.TEST_FILE_CONTAINER || 'medime-file-service-test';
const TEST_CONTAINER_STORE = process.env.TEST_CONTAINER_STORE || '/data';
const AES_KEY_HEX = process.env.AES_ENCRYPTION_KEY;
const STORAGE_BACKEND = process.env.STORAGE_BACKEND || 'r2';

function readEncryptedFromContainer(fileKey) {
  // Read raw bytes back from the container's filesystem (avoids host bind-mount issues on Windows).
  const path = `${TEST_CONTAINER_STORE}/${fileKey}`;
  const b64 = execSync(`docker exec ${TEST_CONTAINER} sh -c "base64 -w0 '${path}'"`, { encoding: 'utf8' }).trim();
  return Buffer.from(b64, 'base64');
}

const describeOrSkip = STORAGE_BACKEND === 'local' ? describe : describe.skip;

describeOrSkip('AES-256-CBC on /upload', () => {
  test('plaintext is encrypted at rest; decryption round-trip succeeds', async () => {
    expect(AES_KEY_HEX).toBeDefined();
    const plaintext = Buffer.from('A'.repeat(32)); // 32 bytes — picks one full CBC block + padding
    const userId = '00000000-0000-0000-0000-000000000001';

    const r = await request(FILE_SERVICE).post('/upload').send({
      file_name: 'aes-test.bin',
      file_data: plaintext.toString('base64'),
      user_id: userId,
    });
    expect(r.status).toBe(200);
    expect(r.body.file_key).toBeDefined();
    expect(r.body.iv).toBeDefined();

    // Read encrypted bytes back from the container's filesystem.
    const enc = readEncryptedFromContainer(r.body.file_key);
    expect(enc.length).toBeGreaterThan(0);

    // 1. Not equal to plaintext
    expect(enc.equals(plaintext)).toBe(false);

    // 2. Length is plaintext rounded UP to 16-byte block (PKCS7 always adds at
    //    least one byte of padding even on exact multiples → 32 → 48).
    const expectedLen = Math.floor(plaintext.length / 16) * 16 + 16;
    expect(enc.length).toBe(expectedLen);

    // 3. Decrypt with AES-256-CBC using the returned IV
    const key = Buffer.from(AES_KEY_HEX, 'hex');
    const iv = Buffer.from(r.body.iv, 'base64');
    expect(iv.length).toBe(16);
    const decipher = crypto.createDecipheriv('aes-256-cbc', key, iv);
    const dec = Buffer.concat([decipher.update(enc), decipher.final()]);
    expect(dec.equals(plaintext)).toBe(true);
  });
});
