#!/usr/bin/env bash
# Remote deploy script — executed on production server via:
#   ssh root@<host> 'bash -s' < scripts/deploy.sh
set -e
cd /opt/medime

echo "=== Running DB migrations (docker cp into container, then psql -f) ==="
run_migration() {
  local src=$1 name
  name=$(basename "$1")
  local cid
  cid=$(docker compose ps -q db)
  [ -z "$cid" ] && echo "SKIP $name: db container not running" && return 0
  docker cp "$src" "$cid:/tmp/$name" || { echo "WARN: cp failed for $name"; return 0; }
  docker compose exec -T db psql -U medime_user -d medime_db -f "/tmp/$name" || echo "WARN: psql failed for $name"
}
run_migration /opt/medime/database/migrations/002_mfa.sql
run_migration /opt/medime/database/migrations/003_admin_setup.sql
run_migration /opt/medime/database/migrations/004_test_accounts.sql
run_migration /opt/medime/database/migrations/005_roles.sql
run_migration /opt/medime/database/migrations/006_pending_email.sql
run_migration /opt/medime/database/migrations/007_clinical_workflow.sql
run_migration /opt/medime/database/migrations/008_ensure_clinical_tables.sql
run_migration /opt/medime/database/migrations/009_admin_permissions.sql
run_migration /opt/medime/database/migrations/010_backfill_entity_staff.sql
run_migration /opt/medime/database/migrations/011_backfill_password_reset_tokens.sql
run_migration /opt/medime/database/migrations/012_backfill_performance_indexes.sql

echo "=== Rebuilding backend ==="
docker compose build backend

echo "=== Rolling restart: recreate backend only ==="
docker compose up -d --no-deps backend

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
