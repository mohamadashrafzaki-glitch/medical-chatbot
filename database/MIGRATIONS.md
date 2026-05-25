# Migration Runner — Idempotency Reference

## Two-Layer Idempotency

Every migration is safe to re-run via two independent guards:

| Layer | Mechanism | Where |
|-------|-----------|-------|
| **SQL-level** | `IF NOT EXISTS` / `IF EXISTS` / `DO $$ BEGIN … END $$` guards on every DDL statement | Each `.sql` file |
| **Runner-level** | `run_migration()` queries `schema_migrations` and skips files already recorded as `applied` | `scripts/deploy.sh` |

Both layers are required: SQL guards protect against broken state if a file runs twice; the runner guard prevents unnecessary re-execution and catches re-runs after partial failures.

---

## schema_migrations Table

Created by `database/migrations/010_schema_migrations_table.sql`:

```sql
CREATE TABLE IF NOT EXISTS schema_migrations (
    id             SERIAL       PRIMARY KEY,
    migration_name VARCHAR(255) NOT NULL UNIQUE,
    applied_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    status         VARCHAR(20)  NOT NULL DEFAULT 'applied'
                       CHECK (status IN ('applied', 'failed'))
);
```

Each row records one migration attempt. `migration_name` is the filename (e.g. `010_schema_migrations_table.sql`). The `UNIQUE` constraint on `migration_name` prevents duplicate rows; the `ON CONFLICT … DO UPDATE` in the runner handles the upsert safely.

---

## run_migration() Flow

```
deploy.sh
  │
  ├─ Bootstrap: CREATE TABLE IF NOT EXISTS schema_migrations
  │  (runs before any migration — safe if table already exists)
  │
  └─ For each *.sql in /opt/medime/database/migrations/ (sorted):
       │
       ├─ SELECT COUNT(*) FROM schema_migrations
       │    WHERE migration_name = '<file>' AND status = 'applied'
       │
       ├─ COUNT = 1 → SKIP (already applied, no-op)
       │
       └─ COUNT = 0 → docker cp + psql -f
            │
            ├─ psql succeeds → INSERT … ON CONFLICT DO UPDATE (status = 'applied')
            │                   echo "APPLIED <file>"
            │
            └─ psql fails    → INSERT … ON CONFLICT DO UPDATE (status = 'failed')
                               echo "ERROR <file>: psql failed"
                               return 1  ← deploy aborts
```

### Why glob-based discovery

Migrations are discovered with `ls /opt/medime/database/migrations/*.sql | sort`. New migration files are picked up automatically on the next deploy without modifying any workflow file. The sort guarantees monotonic execution order (000 before 001, etc.).

### Status values

| status | Meaning | Runner action on re-run |
|--------|---------|------------------------|
| `applied` | Migration ran and succeeded | **Skip** |
| `failed` | Migration ran and psql exited non-zero | **Retry** (re-executes) |

A `failed` row does not block re-execution. Fix the SQL, re-deploy, and the runner retries the file.

---

## Verification Test

`tests/database/validate-migration-runner.sh` asserts the complete idempotency contract without requiring Docker or a live database. Run it locally:

```bash
bash tests/database/validate-migration-runner.sh
```

Checks covered:
- `deploy.sh` passes bash syntax check
- Bootstrap block present before first migration runs
- `run_migration()` queries `schema_migrations` before executing SQL
- `status='applied'` filter present
- SKIP / APPLIED / ERROR operator echoes present
- `ON CONFLICT DO UPDATE` upsert used for recording
- Migrations discovered via sorted glob (no manual wiring needed)
- `010_schema_migrations_table.sql` uses `IF NOT EXISTS` guard
- `migration_name` has `UNIQUE` constraint
- `status` has `CHECK` constraint

---

## Adding a New Migration

1. Create `database/migrations/NNN_descriptive_name.sql` (next number after last).
2. Start with the standard header:
   ```sql
   -- Migration NNN: <one-line purpose>
   -- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)
   ```
3. Use `IF NOT EXISTS` / `IF EXISTS` / `DO $$ BEGIN … END $$` on every DDL statement.
4. `scp` the file to `/opt/medime/database/migrations/` on the server — the runner picks it up automatically on next deploy.
5. Add a row to `database/rollback/README.md` migration map.
