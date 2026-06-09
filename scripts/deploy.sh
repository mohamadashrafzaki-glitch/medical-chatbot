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
for _mig in $(ls /opt/medime/database/migrations/*.sql 2>/dev/null | sort); do
  run_migration "$_mig"
done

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
if curl -sf http://localhost:3000/api/health > /dev/null 2>&1; then
  echo "Backend healthy"
else
  echo "ERROR: backend did not become healthy after 60s — deploy failed"
  exit 1
fi

echo "=== Tail logs ==="
docker compose logs --tail=20 backend

echo "=== Seeding Uptime Kuma monitors ==="
set +e
# Source .env safely — `xargs` export mangles values with special chars (e.g. @ in
# UPTIME_KUMA_ADMIN_PASSWORD), which breaks Kuma login at seed time.
set -a; [ -f /opt/medime/.env ] && . /opt/medime/.env; set +a
# Uptime Kuma v1 uses a Socket.IO API (no REST). Run the Node seeder in a
# throwaway container that shares the Kuma container's network namespace, so it
# reaches the dashboard at localhost:3001. node_modules persists in the mounted
# dir, so npm install is a fast no-op on subsequent deploys.
docker run --rm \
  --network container:medime-uptime-kuma \
  -v /opt/medime/monitoring:/seed -w /seed \
  -e UPTIME_KUMA_URL=http://localhost:3001 \
  -e UPTIME_KUMA_ADMIN_USER \
  -e UPTIME_KUMA_ADMIN_PASSWORD \
  -e ALERT_EMAIL -e ADMIN_EMAIL \
  -e RESEND_API_KEY -e SMTP_PASS -e SMTP_HOST -e SMTP_PORT -e SMTP_USER -e SMTP_FROM \
  node:20-alpine sh -c 'npm install --silent --no-audit --no-fund >/dev/null 2>&1 && node seed-monitors.js' \
  || echo "WARN: Monitor seeding failed — configure manually at https://monitor.medime.dev"
set -e
