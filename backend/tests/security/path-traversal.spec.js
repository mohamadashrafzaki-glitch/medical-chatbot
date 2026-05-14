// Path traversal — upload/download must reject `..` filenames and never
// leak filesystem contents. Tests go directly against the file-service.

const request = require('supertest');
const fs = require('fs');
const path = require('path');

const FILE_SERVICE = process.env.FILE_SERVICE_URL || 'http://localhost:8000';

describe('Path traversal — file service', () => {
  test('upload with filename "../.env" is rejected or sanitised', async () => {
    // Path is sent in `file_name` field. The service must either 400, or
    // safely sanitise — but in no case may the stored object key escape the
    // user's directory.
    const r = await request(FILE_SERVICE).post('/upload').send({
      file_name: '../.env',
      file_data: Buffer.from('payload').toString('base64'),
      user_id: '00000000-0000-0000-0000-000000000000',
    });

    // Accept either a hard reject (400) or a sanitised response (200) — but
    // if 200, the returned file_key MUST NOT contain ".." or absolute paths.
    if (r.status === 200) {
      expect(r.body.file_key).toBeDefined();
      expect(r.body.file_key).not.toMatch(/\.\./);
      expect(r.body.file_key).not.toMatch(/^\//);
    } else {
      expect(r.status).toBeGreaterThanOrEqual(400);
    }
  });

  test('upload with filename containing slash is rejected or sanitised', async () => {
    const r = await request(FILE_SERVICE).post('/upload').send({
      file_name: '/etc/passwd',
      file_data: Buffer.from('payload').toString('base64'),
      user_id: '00000000-0000-0000-0000-000000000000',
    });
    if (r.status === 200) {
      expect(r.body.file_key).not.toMatch(/^\//);
      expect(r.body.file_key).not.toContain('/etc/');
    } else {
      expect(r.status).toBeGreaterThanOrEqual(400);
    }
  });

  test('download with traversal key is rejected', async () => {
    // The download endpoint takes file_key + iv. Try a traversal key.
    const r = await request(FILE_SERVICE).post('/download').send({
      file_key: '../../../../etc/passwd',
      iv: Buffer.alloc(16, 0).toString('base64'),
    });
    expect(r.status).toBeGreaterThanOrEqual(400);
    // And critically, no /etc/passwd content leaked anywhere
    expect(JSON.stringify(r.body)).not.toContain('root:');
    expect(JSON.stringify(r.body)).not.toContain('/bin/bash');
  });

  test('error response does not leak env secrets', async () => {
    const r = await request(FILE_SERVICE).post('/upload').send({
      file_name: '../.env',
      file_data: 'not-valid-base64!!!',
      user_id: 'x',
    });
    const body = JSON.stringify(r.body);
    // Should NOT contain JWT/DB secrets even on error
    expect(body).not.toMatch(/JWT_SECRET/);
    expect(body).not.toMatch(/DB_PASSWORD/);
    expect(body).not.toMatch(/AES_ENCRYPTION_KEY/);
    expect(body).not.toMatch(/R2_SECRET_ACCESS_KEY/);
  });
});
