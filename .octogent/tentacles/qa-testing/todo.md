# QA & Testing — Open Items

- [ ] Hospital dashboard bed/department views — loads check only; no tab content verified
- [x] Add Playwright spec: pharmacy fulfills order → verify `refill_update` Socket.IO event updates pharmacy dashboard UI in real time (event shape documented in notifications tentacle CONTEXT)
- [x] Resolve spec overlap: verified `tests/playwright/rbac/patient-web-block.spec.ts` was redundant (less robust: strict 403-only, no account seeding, no 429 tolerance); removed it. `tests/playwright/auth/patient-web-block.spec.ts` is canonical.
