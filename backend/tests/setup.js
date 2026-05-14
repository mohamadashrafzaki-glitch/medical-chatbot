// Shared test setup. Bootstraps a separate `medime_db_test` schema from
// database/schema.sql so security tests don't pollute the live DB.
//
// Required env (set in CI or .env.test):
//   TEST_DATABASE_URL — e.g. postgresql://medime_user:pass@localhost:5432/medime_db_test
//
// Falls back to the production DB ONLY when explicitly opted in.

const fs = require('fs');
const path = require('path');
const { Client } = require('pg');

const TEST_DB_URL = process.env.TEST_DATABASE_URL
  || 'postgresql://medime_user:medime_secure_pass@localhost:5432/medime_db_test';

async function resetTestSchema() {
  // Recreate schema. Drop everything and replay schema.sql.
  const admin = new Client({ connectionString: TEST_DB_URL });
  await admin.connect();
  try {
    await admin.query(`DROP SCHEMA IF EXISTS public CASCADE`);
    await admin.query(`CREATE SCHEMA public`);
    const schemaSql = fs.readFileSync(
      path.join(__dirname, '..', '..', 'database', 'schema.sql'), 'utf8'
    );
    await admin.query(schemaSql);
  } finally {
    await admin.end();
  }
}

module.exports = { TEST_DB_URL, resetTestSchema };
