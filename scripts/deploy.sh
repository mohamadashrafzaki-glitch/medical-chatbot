#!/usr/bin/env bash
# Remote deploy script — executed on production server via:
#   ssh root@<host> 'bash -s' < scripts/deploy.sh
set -e
cd /opt/medime

echo "=== Bootstrapping schema_migrations tracking table ==="
_boot_cid=$(docker compose ps -q db)
if [ -n "$_boot_cid" ]; then
  docker compose exec -T db psql -U medime_user -d medime_db -c "
    CREATE TABLE IF NOT EXISTS schema_migrations (
      id             SERIAL       PRIMARY KEY,
      migration_name VARCHAR(255) NOT NULL UNIQUE,
      applied_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
      status         VARCHAR(20)  NOT NULL DEFAULT 'applied'
                         CHECK (status IN ('applied', 'failed'))
    );" > /dev/null \
    && echo "schema_migrations table ready" \
    || echo "WARN: could not bootstrap schema_migrations — status tracking unavailable"
fi

# run_migration <path>
#   SKIP    — already recorded as applied in schema_migrations
#   APPLIED — ran successfully, recorded in schema_migrations
#   ERROR   — psql failed; status recorded as 'failed', deploy aborts
run_migration() {
  local src=$1 name
  name=$(basename "$1")
  local cid
  cid=$(docker compose ps -q db)
  [ -z "$cid" ] && echo "SKIP $name: db container not running" && return 0

  local applied
  applied=$(docker compose exec -T db psql -U medime_user -d medime_db -tAc \
    "SELECT COUNT(*) FROM schema_migrations WHERE migration_name='$name' AND status='applied'" \
    2>/dev/null | tr -d '[:space:]' || echo "0")
  if [ "$applied" = "1" ]; then
    echo "SKIP $name: already applied"
    return 0
  fi

  docker cp "$src" "$cid:/tmp/$name" \
    || { echo "ERROR $name: docker cp failed"; return 1; }

  if docker compose exec -T db psql -U medime_user -d medime_db -f "/tmp/$name"; then
    docker compose exec -T db psql -U medime_user -d medime_db -c \
      "INSERT INTO schema_migrations (migration_name, status) VALUES ('$name', 'applied')
       ON CONFLICT (migration_name) DO UPDATE SET applied_at = NOW(), status = 'applied';" \
      > /dev/null 2>&1 || true
    echo "APPLIED $name"
  else
    docker compose exec -T db psql -U medime_user -d medime_db -c \
      "INSERT INTO schema_migrations (migration_name, status) VALUES ('$name', 'failed')
       ON CONFLICT (migration_name) DO UPDATE SET applied_at = NOW(), status = 'failed';" \
      > /dev/null 2>&1 || true
    echo "ERROR $name: psql failed"
    return 1
  fi
}

echo "=== Running DB migrations ==="
run_migration /opt/medime/database/migrations/002_mfa.sql
run_migration /opt/medime/database/migrations/003_admin_setup.sql
run_migration /opt/medime/database/migrations/004_test_accounts.sql
run_migration /opt/medime/database/migrations/005_roles.sql
run_migration /opt/medime/database/migrations/006_pending_email.sql
run_migration /opt/medime/database/migrations/007_clinical_workflow.sql
run_migration /opt/medime/database/migrations/008_ensure_clinical_tables.sql
run_migration /opt/medime/database/migrations/009_admin_permissions.sql
run_migration /opt/medime/database/migrations/010_schema_migrations_table.sql
run_migration /opt/medime/database/migrations/011_hot_path_indexes.sql
run_migration /opt/medime/database/migrations/012_backfill_entity_staff.sql
run_migration /opt/medime/database/migrations/013_backfill_password_reset_tokens.sql
run_migration /opt/medime/database/migrations/014_backfill_performance_indexes.sql
run_migration /opt/medime/database/migrations/015_crm.sql

echo "=== Rebuilding backend ==="
docker compose build backend

# Restart mode decision:
#   Default  → backend-only restart (~5s downtime).
#              Safe for: backend code, website HTML/JS/CSS, nginx config changes.
#   Full-stack → bring everything down then up (~30s downtime).
#              Required when docker-compose.yml itself changes:
#                - new service added or removed
#                - network/volume topology changed
#                - environment variable blocks changed in compose file
#              Trigger: DEPLOY_FULL_STACK=1 bash scripts/deploy.sh
if [ "${DEPLOY_FULL_STACK:-0}" = "1" ]; then
  echo "=== Full-stack restart (DEPLOY_FULL_STACK=1) ==="
  docker compose down --timeout 30 --remove-orphans
  docker compose up -d
else
  echo "=== Rolling restart: recreate backend only (no downtime for other services) ==="
  docker compose up -d --no-deps backend
fi

echo "=== Graceful nginx reload (picks up config changes, no downtime) ==="
docker compose exec -T website-provider      nginx -s reload || true
docker compose exec -T website-admin         nginx -s reload || true
docker compose exec -T website-provider-dash nginx -s reload || true

echo "=== Waiting for backend to become healthy (up to 60s) ==="
for i in $(seq 1 12); do
  sleep 5
  if curl -sf http://localhost:3000/api/health > /dev/null 2>&1; then
    echo "Backend healthy after $((i*5))s"
    break
  fi
  echo "Waiting... attempt $i/12"
done

echo "=== Health check ==="
curl -sf http://localhost:3000/api/health && echo "Backend healthy" || echo "WARNING: health check failed"

echo "=== Tail logs ==="
docker compose logs --tail=20 backend

echo "=== Seeding Uptime Kuma monitors ==="
set +e
export $(grep -v '^#' /opt/medime/.env | grep -v '^$' | xargs -d '\n') 2>/dev/null
UPTIME_KUMA_URL=http://localhost:3004 \
  bash /opt/medime/monitoring/setup-monitors.sh \
  || echo "WARN: Monitor seeding failed — configure manually at https://monitor.medime.dev"
set -e
