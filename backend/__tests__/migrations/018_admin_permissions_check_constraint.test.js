'use strict';

const fs = require('fs');
const path = require('path');

const MIGRATION_PATH = path.resolve(
  __dirname,
  '../../../database/migrations/018_admin_permissions_check_constraint.sql'
);

describe('Migration 018 — admin_permissions CHECK constraint', () => {
  let sql;

  beforeAll(() => {
    sql = fs.readFileSync(MIGRATION_PATH, 'utf8');
  });

  it('migration file exists', () => {
    expect(fs.existsSync(MIGRATION_PATH)).toBe(true);
  });

  it('targets the users table', () => {
    expect(sql).toMatch(/ALTER TABLE users/i);
  });

  it('adds the expected constraint name', () => {
    expect(sql).toMatch(/check_admin_permissions_is_object/);
  });

  it('uses IS JSON OBJECT predicate (PostgreSQL 16+)', () => {
    expect(sql).toMatch(/IS JSON OBJECT/i);
  });

  it('is idempotent — guarded by IF NOT EXISTS check', () => {
    expect(sql).toMatch(/IF NOT EXISTS/i);
    expect(sql).toMatch(/constraint_name\s*=\s*'check_admin_permissions_is_object'/i);
  });
});
