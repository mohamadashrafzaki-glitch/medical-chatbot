'use strict';

const fs = require('fs');
const path = require('path');

const MIGRATION_PATH = path.resolve(
  __dirname,
  '../../../database/migrations/020_audit_logs_retention.sql'
);

describe('Migration 020 — audit_logs 2-year retention', () => {
  let sql;

  beforeAll(() => {
    sql = fs.readFileSync(MIGRATION_PATH, 'utf8');
  });

  it('migration file exists', () => {
    expect(fs.existsSync(MIGRATION_PATH)).toBe(true);
  });

  it('documents 730-day retention on audit_logs via COMMENT', () => {
    expect(sql).toMatch(/COMMENT ON TABLE audit_logs/i);
    expect(sql).toMatch(/730/);
  });

  it('creates audit_logs_archive table', () => {
    expect(sql).toMatch(/CREATE TABLE IF NOT EXISTS audit_logs_archive/i);
  });

  it('archive table has no FK constraints', () => {
    // Self-contained cold store — no REFERENCES clauses
    const archiveBlock = sql.slice(sql.search(/audit_logs_archive/i));
    expect(archiveBlock).not.toMatch(/REFERENCES/i);
  });

  it('adds created_at index on live audit_logs table for efficient range scans', () => {
    expect(sql).toMatch(/CREATE INDEX IF NOT EXISTS idx_audit_logs_created_at/i);
    expect(sql).toMatch(/ON audit_logs \(created_at\)/i);
  });

  it('creates purge_old_audit_logs() function', () => {
    expect(sql).toMatch(/CREATE OR REPLACE FUNCTION purge_old_audit_logs/i);
  });

  it('purge function defaults to 730-day retention', () => {
    expect(sql).toMatch(/retention_days INTEGER DEFAULT 730/i);
  });

  it('purge function moves rows to archive (not hard-delete)', () => {
    expect(sql).toMatch(/INSERT INTO audit_logs_archive/i);
    expect(sql).toMatch(/DELETE FROM audit_logs/i);
  });

  it('purge function uses RETURNING for atomic move', () => {
    expect(sql).toMatch(/RETURNING/i);
  });

  it('is idempotent — uses IF NOT EXISTS guards', () => {
    expect(sql).toMatch(/IF NOT EXISTS/i);
    expect(sql).toMatch(/CREATE OR REPLACE FUNCTION/i);
  });

  it('documents scheduling instructions in function COMMENT', () => {
    expect(sql).toMatch(/COMMENT ON FUNCTION purge_old_audit_logs/i);
    expect(sql).toMatch(/monthly|cron/i);
  });
});
