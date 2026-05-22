#!/usr/bin/env bash
# pg_dump → gzip → upload to Cloudflare R2 → rotate old backups
set -euo pipefail

: "${PGHOST:?Need PGHOST}" "${PGUSER:?Need PGUSER}" "${PGPASSWORD:?Need PGPASSWORD}" "${PGDATABASE:?Need PGDATABASE}"
: "${R2_ACCOUNT_ID:?Need R2_ACCOUNT_ID}" "${R2_ACCESS_KEY_ID:?Need R2_ACCESS_KEY_ID}"
: "${R2_SECRET_ACCESS_KEY:?Need R2_SECRET_ACCESS_KEY}" "${R2_BUCKET_NAME:?Need R2_BUCKET_NAME}"

KEEP_BACKUPS="${BACKUP_KEEP_DAYS:-7}"
PREFIX="backups/"
TIMESTAMP=$(date -u +"%Y%m%d_%H%M%S")
FILENAME="medime_${TIMESTAMP}.sql.gz"
TMPFILE="/tmp/${FILENAME}"
R2_ENDPOINT="https://${R2_ACCOUNT_ID}.r2.cloudflarestorage.com"

export AWS_ACCESS_KEY_ID="${R2_ACCESS_KEY_ID}"
export AWS_SECRET_ACCESS_KEY="${R2_SECRET_ACCESS_KEY}"
export AWS_DEFAULT_REGION="auto"

log() { echo "[$(date -u +%FT%TZ)] $*"; }

# Clean up temp file on any exit (success, error, or signal)
cleanup() { rm -f "${TMPFILE}"; }
trap cleanup EXIT

log "Starting backup: ${FILENAME}"

# Use a named pipe to detect pg_dump failures even through the gzip pipe.
# Without this, set -e does not catch pg_dump errors in a pipeline.
PIPE=$(mktemp -u /tmp/pgdump_pipe_XXXXXX)
mkfifo "${PIPE}"
trap 'rm -f "${PIPE}"; cleanup' EXIT

pg_dump \
  -h "${PGHOST}" \
  -U "${PGUSER}" \
  -d "${PGDATABASE}" \
  --no-owner \
  --no-acl \
  > "${PIPE}" &
PG_PID=$!

gzip -9 < "${PIPE}" > "${TMPFILE}"
rm -f "${PIPE}"

wait "${PG_PID}" || { log "ERROR: pg_dump failed (exit $?)"; exit 1; }

DUMP_SIZE=$(du -sh "${TMPFILE}" | cut -f1)
log "Dump complete: ${DUMP_SIZE}"

# Sanity-check: a valid gzip'd SQL dump must be at least 1 KB
DUMP_BYTES=$(stat -c%s "${TMPFILE}" 2>/dev/null || stat -f%z "${TMPFILE}")
if [ "${DUMP_BYTES}" -lt 1024 ]; then
  log "ERROR: dump file is suspiciously small (${DUMP_BYTES} bytes) — aborting upload"
  exit 1
fi

aws s3 cp "${TMPFILE}" "s3://${R2_BUCKET_NAME}/${PREFIX}${FILENAME}" \
  --endpoint-url "${R2_ENDPOINT}" \
  --no-progress

log "Uploaded: ${PREFIX}${FILENAME}"

# Rotate: keep last KEEP_BACKUPS; delete oldest excess
BACKUP_LIST=$(aws s3 ls "s3://${R2_BUCKET_NAME}/${PREFIX}" \
  --endpoint-url "${R2_ENDPOINT}" \
  | awk '{print $4}' \
  | grep -E '^medime_[0-9]{8}_[0-9]{6}\.sql\.gz$' \
  | sort)

TOTAL=$(printf '%s\n' "${BACKUP_LIST}" | grep -c . 2>/dev/null || echo 0)
DELETE_COUNT=$(( TOTAL > KEEP_BACKUPS ? TOTAL - KEEP_BACKUPS : 0 ))

if [ "${DELETE_COUNT}" -gt 0 ]; then
  log "Rotating: deleting ${DELETE_COUNT} old backup(s), keeping ${KEEP_BACKUPS}"
  printf '%s\n' "${BACKUP_LIST}" | head -n "${DELETE_COUNT}" | while IFS= read -r obj; do
    [ -z "${obj}" ] && continue
    log "Deleting: ${obj}"
    aws s3 rm "s3://${R2_BUCKET_NAME}/${PREFIX}${obj}" \
      --endpoint-url "${R2_ENDPOINT}"
  done
fi

log "Done"
