# MediMe — E2E QA & Security Suite

## Layout

```
tests/
├── playwright/                         Playwright (web) — canonical E2E suite
│   ├── auth/                           login, redirect, lockout, admin-login specs
│   ├── rbac/                           cross-role 401/403 matrix
│   ├── clickability/                   per-dashboard click-every-control sweep
│   ├── dashboards/                     dashboard smoke tests (provider, admin, dark-mode)
│   ├── medime-full-journey.spec.ts     9-step cross-role end-to-end journey
│   └── fixtures/                       seed, auth, clickability helpers
├── generate_test_report.js             aggregator → MEDIME_MASTER_TEST_REPORT.md
└── run-all.sh                          single entry point

backend/tests/security/                 Jest (API)
├── jwt-tampering.spec.js               5 tampered-JWT cases
├── path-traversal.spec.js              ../.env, /etc/passwd, secret-leak
├── upload-encryption.spec.js           AES-256-CBC round-trip on /upload
└── rbac.spec.js                        API-layer 403 matrix

medime_app/integration_test/            Flutter
├── auth_flow_test.dart                 patient login → home shell
├── family_load_test.dart               regression: family page must not hang
└── lab_results_test.dart               2-tab page renders
```

## One-shot run

```bash
bash tests/run-all.sh
cat MEDIME_MASTER_TEST_REPORT.md
```

## Prerequisites

- Backend + provider + admin nginx running locally (`docker compose up -d`).
- A separate test DB `medime_db_test` (see `backend/tests/setup.js`).
- For AES upload test: file-service launched with `STORAGE_BACKEND=local`.
- For Flutter: an Android emulator booted + reachable via `10.0.2.2`.
- Environment:
  - `ADMIN_EMAIL`, `ADMIN_PASSWORD` (for admin specs)
  - `JWT_SECRET` (for crafting expired tokens in the JWT-tampering test)
  - `AES_ENCRYPTION_KEY` (must match the file-service's key)

## Policy

- Mobile suite NOT running ⇒ master report **fails**. This is by design.
- Destructive controls (`Delete`, `Deactivate`, `Sign Out`) are skipped from the
  clickability sweep. The skip lists live inside each `clickability/*.spec.ts`
  and are designed to be audited at review time.
