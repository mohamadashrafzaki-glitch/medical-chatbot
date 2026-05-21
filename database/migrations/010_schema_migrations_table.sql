-- Migration 010: schema_migrations tracking table for applied/skipped status
-- Safe to re-run (uses IF NOT EXISTS throughout)

CREATE TABLE IF NOT EXISTS schema_migrations (
    id             SERIAL      PRIMARY KEY,
    migration_name VARCHAR(255) NOT NULL UNIQUE,
    applied_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    status         VARCHAR(20)  NOT NULL DEFAULT 'applied'
                       CHECK (status IN ('applied', 'failed'))
);
