# MediMe — Production Deployment Guide

## Overview

Deployment is a two-step process:
1. **First-time only:** SSH into the server and create the `.env` file manually.
2. **Every deploy:** Run `./deploy_live.sh` from your local machine.

---

## Step 1 — First-Time Server Setup

### 1.1 Install Docker on the server

```bash
ssh root@167.99.247.130

# Install Docker
curl -fsSL https://get.docker.com | sh

# Install Docker Compose plugin
apt-get install -y docker-compose-plugin

# Verify
docker compose version
```

### 1.2 Create the project directory

```bash
mkdir -p /root/medime
```

### 1.3 Create the production `.env` file

```bash
nano /root/medime/.env
```

Paste the following, replacing every `CHANGE_ME` value:

```env
# ── Environment ──────────────────────────────────────────────────────────────
NODE_ENV=production
PORT=3000

# ── Database (Docker Compose internal — host = service name "db") ─────────
DB_HOST=db
DB_PORT=5432
DB_NAME=medime_db
DB_USER=medime_user
DB_PASSWORD=CHANGE_ME_strong_db_password
DB_SSL=false
DATABASE_URL=postgresql://medime_user:CHANGE_ME_strong_db_password@db:5432/medime_db

# ── JWT Secrets (generate: openssl rand -hex 64) ──────────────────────────
JWT_SECRET=CHANGE_ME_openssl_rand_hex_64
JWT_REFRESH_SECRET=CHANGE_ME_openssl_rand_hex_64
JWT_EXPIRES_IN=15m
JWT_REFRESH_EXPIRES_IN=7d

# ── Admin Account ─────────────────────────────────────────────────────────
ADMIN_EMAIL=your-admin@email.com
ADMIN_PASSWORD=CHANGE_ME_strong_admin_password

# ── DoctorBot triage engine (in-stack LangGraph + Ollama) ─────────────────
# DoctorBot routes to the on-prem LangGraph triage engine (triage-engine
# service) at TRIAGE_URL over the internal Docker network. The LLM (Ollama)
# ONLY extracts symptoms into structured keys; a deterministic algorithm
# produces the ≤3 diagnoses + specialty + booking signal. Gemini is NOT used.
TRIAGE_URL=http://triage-engine:8000
TRIAGE_SHARED_KEY=CHANGE_ME_openssl_rand_hex_32
OLLAMA_ORACLE_MODEL=llama3.1:8b
# Optional non-PHI fallback router (free-tier LLM keys; engine-down only, never
# receives patient PHI): CEREBRAS_API_KEYS / GROQ_API_KEYS / GOOGLE_AI_API_KEYS
# / SAMBANOVA_API_KEYS / OPENROUTER_API_KEYS. GEMINI_API_KEY is legacy/unused.
GEMINI_API_KEY=CHANGE_ME

# ── Cloudflare R2 (Encrypted File Storage) ───────────────────────────────
R2_ACCOUNT_ID=CHANGE_ME
R2_ACCESS_KEY_ID=CHANGE_ME
R2_SECRET_ACCESS_KEY=CHANGE_ME
R2_BUCKET_NAME=medime
R2_PUBLIC_URL=CHANGE_ME

# ── AES-256 Encryption (generate: openssl rand -hex 32) ──────────────────
AES_ENCRYPTION_KEY=CHANGE_ME_openssl_rand_hex_32

# ── CORS — production origins only ───────────────────────────────────────
# During initial testing before DNS is live, add: ,http://167.99.247.130:3001
CORS_ORIGIN=https://medime.dev,https://www.medime.dev,https://admin.medime.dev

# ── Firebase FCM (Push Notifications) ────────────────────────────────────
FIREBASE_PROJECT_ID=CHANGE_ME
FIREBASE_PRIVATE_KEY="CHANGE_ME"
FIREBASE_CLIENT_EMAIL=CHANGE_ME

# ── Email (Resend API) ────────────────────────────────────────────────────
RESEND_API_KEY=CHANGE_ME
SMTP_FROM=noreply@medime.dev

# ── Internal service URL (do not change) ─────────────────────────────────
FILE_SERVICE_URL=http://file-service:8000
```

> **Important:** `DB_HOST=db` and `DATABASE_URL=...@db:5432/...` use the Docker Compose
> service name `db`, not `localhost`. This is correct and required.

### 1.4 Set strict file permissions on `.env`

```bash
chmod 600 /root/medime/.env
```

---

## Step 2 — Configure SSH Key Auth (local machine)

The deploy script uses SSH without a password. Set this up once:

```bash
# On your local machine — copy your public key to the server
ssh-copy-id root@167.99.247.130
```

---

## Step 3 — Run the Deploy Script

From the **root of the project** on your local machine:

```bash
chmod +x deploy_live.sh
./deploy_live.sh
```

The script will:
1. `rsync` all project files to `/root/medime` (excludes `.env`, `node_modules`, `.git`, `medime_app`)
2. SSH into the server and run `docker compose build --no-cache`
3. Run `docker compose up -d --remove-orphans`
4. Print the live URLs

---

## Step 4 — Build & Release Flutter APK

Run this on your **local machine** from the `medime_app/` directory:

```bash
cd medime_app

# Clean previous build artifacts
flutter clean
flutter pub get

# Build release APK (points to https://medime.dev/api — hardcoded in api_client.dart)
flutter build apk --release

# APK output location:
# medime_app/build/app/outputs/flutter-apk/app-release.apk
```

For an App Bundle (required for Google Play):

```bash
flutter build appbundle --release
# Output: medime_app/build/app/outputs/bundle/release/app-release.aab
```

---

## Useful Commands (run on server via SSH)

```bash
# Stream live logs
ssh root@167.99.247.130 "cd /root/medime && docker compose logs -f backend"

# Check all container statuses
ssh root@167.99.247.130 "cd /root/medime && docker compose ps"

# Restart a single service without rebuilding
ssh root@167.99.247.130 "cd /root/medime && docker compose restart backend"

# Check API health
curl https://medime.dev/api/health
```

---

## DNS Configuration (DigitalOcean)

Point these A records to `167.99.247.130`:

| Hostname | Type | Value |
|----------|------|-------|
| `@` | A | `167.99.247.130` |
| `www` | A | `167.99.247.130` |
| `admin` | A | `167.99.247.130` |

Caddy (included in `docker-compose.yml`) handles TLS automatically via Let's Encrypt once DNS resolves.
Start Caddy with: `docker compose --profile production up -d`
