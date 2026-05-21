// Jest global setup — inject env vars before any module is loaded.
// Referenced via Jest's setupFiles option or required at the top of each test.

process.env.JWT_SECRET = 'test-jwt-secret-32chars-minimum-ok';
process.env.JWT_REFRESH_SECRET = 'test-refresh-secret-32chars-minok';
process.env.AES_ENCRYPTION_KEY = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa0';
process.env.DATABASE_URL = 'postgresql://test:test@localhost:5432/testdb';
process.env.NODE_ENV = 'test';
