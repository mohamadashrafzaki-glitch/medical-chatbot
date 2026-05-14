#!/usr/bin/env bash
# MediMe — Production Deployment Script
# Usage: ./deploy_live.sh
# Prerequisites: The SSH private key file must exist at SSH_KEY_PATH.
set -euo pipefail

# ── Config ────────────────────────────────────────────────────────────────────
SERVER_USER="root"
SERVER_IP="167.99.247.130"
PROJECT_DIR="/root/medime"
SSH_KEY_PATH="$(cd "$(dirname "$0")" && pwd)/Medime ssh key"
# ─────────────────────────────────────────────────────────────────────────────

SSH_OPTS="-i \"${SSH_KEY_PATH}\" -o StrictHostKeyChecking=accept-new"

echo "🚀 Deploying MediMe to ${SERVER_USER}@${SERVER_IP}:${PROJECT_DIR}"
echo "   Using key: ${SSH_KEY_PATH}"

# ── Step 1: Sync project files ─────────────────────────────────────────────
echo "📦 Syncing files..."
rsync -avz --progress \
  -e "ssh -i \"${SSH_KEY_PATH}\" -o StrictHostKeyChecking=accept-new" \
  --exclude '.git/' \
  --exclude 'node_modules/' \
  --exclude '__pycache__/' \
  --exclude '*.pyc' \
  --exclude '*.egg-info/' \
  --exclude '.env' \
  --exclude '.env.local' \
  --exclude 'medime_app/' \
  --exclude '.claude/' \
  --exclude 'graphify-out/' \
  --exclude '*.sh' \
  ./ "${SERVER_USER}@${SERVER_IP}:${PROJECT_DIR}/"

# ── Step 2: Build & start containers on the server ────────────────────────
echo "🐳 Building and starting Docker containers..."
ssh -i "${SSH_KEY_PATH}" -o StrictHostKeyChecking=accept-new "${SERVER_USER}@${SERVER_IP}" bash -s << EOF
  set -euo pipefail
  cd "${PROJECT_DIR}"

  # Verify .env exists before proceeding
  if [ ! -f .env ]; then
    echo "❌ ERROR: No .env file found at ${PROJECT_DIR}/.env"
    echo "   Create it first. See DEPLOYMENT_README.md for instructions."
    exit 1
  fi

  echo "🔨 Building images..."
  docker compose build --no-cache

  echo "▶️  Starting services..."
  docker compose up -d --remove-orphans

  echo "⏳ Waiting for backend health check..."
  sleep 8
  docker compose ps
EOF

echo ""
echo "✅ Deployment complete!"
echo "   Provider portal : https://medime.dev"
echo "   Admin portal    : https://admin.medime.dev"
echo "   API health      : https://medime.dev/api/health"
