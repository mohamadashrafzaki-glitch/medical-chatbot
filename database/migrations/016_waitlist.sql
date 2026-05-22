CREATE TABLE IF NOT EXISTS waitlist (
  id          SERIAL PRIMARY KEY,
  email       TEXT NOT NULL,
  subscribed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  ip_hash     TEXT,
  notified    BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_waitlist_email ON waitlist (LOWER(TRIM(email)));
CREATE INDEX IF NOT EXISTS idx_waitlist_notified ON waitlist (notified) WHERE notified = FALSE;
