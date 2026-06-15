# MediMe Patient Journey — Side-by-Side Re-Recording (2026-06-15) — Segment 01 VALIDATION GATE

**Status:** Segment 01 recorded up to the **Verify Email** screen. Validation gate result below.
**Output target:** `journey_sidebyside.mp4` — app LEFT (500px) | provider portal RIGHT (1100px), 1600x720, 30fps, yuv420p. (Not yet produced — gated on Segment 01 sign-off.)
**Emulator:** AVD Pixel_4 / `sdk_gphone_x86_64`, 1080x2280, `com.medime.app`, `releases/MediMe.apk` (re-installed this run, `adb install -r` → **Success**).
**Backend:** live `medime.dev` (`/api/health` → `{"status":"ok"}`). Migration `058_user_profiles_registration_columns.sql` present + applied (REG-500 fix).
**Recorded patient:** John Doe / `moussa03mohamed+rec0615@gmail.com` / password `Patient2026` (symbol-free; on-camera OK). Country code +1, Egypt/Cairo address, O+, Asthma, Penicillin, Healthcare occupation, emergency contact Jane Doe (Spouse).

> Media git-ignored; only this manifest is committed.

---

## Segment 01 — sub-step results (driven by hand via adb, per-keystroke, @ via keyevent 77)

| Sub-step | Screen | Result |
|---|---|---|
| 01a Account | First John / Last Doe / email / password (strength bar fills) / confirm → Continue | ✅ clean — `redo/app/c01a_account.mp4` |
| 01b Identity | Country +1 US · DOB picker 15/01/2001 · Biological Sex **Male** (highlights) · Phone 5551234567 · ID Type National ID · ID Number → Continue | ✅ clean — `redo/app/c01b_identity.mp4` |
| 01c Location | Street "123 Main Street, Apt 4B" · Country **Egypt** · City **Cairo** · Emergency Contact: Jane Doe / Spouse (phone widget quirk, below) → Continue | ✅ UI (partial clip `redo/app/c01c2_location.mp4`) |
| 01d Health | Blood **O+** · Height 170 · Weight 70 · Chronic **Asthma** · Allergy **Penicillin** · Occupation **Healthcare** · both consents ticked → **Complete Registration** | ✅ all chips/fields verified on screen |
| Complete Registration | POST `/auth/register` | ✅ **NO 500** → `requiresEmailVerification:true` (201). Migration 058 fix CONFIRMED LIVE. |
| 01e Verify Email | "Verify Your Email · Code sent to moussa03mohamed+rec0615@gmail.com" + 6-digit input | ✅ screen rendered correctly |
| 01e OTP fetch + type | fetch 6-digit code off-camera from Gmail, type on camera, Verify | ❌ **BLOCKED** — see REC-OTP-DELIVERY |
| 01f Complete + Home | "Welcome, John!" Complete screen → Go to Home → Home (greeting, DoctorBot card, quick actions) | ⚠ reached Home as authenticated John, but verification was satisfied by a **non-OTP path** (not the required on-camera OTP entry) |

---

## VALIDATION GATE — honest outcome

**PASSED:** The blocker that dead-ended the prior run — **Complete Registration → 500** — is **fixed and confirmed live**. The full 4-step wizard submitted cleanly and the app advanced to the **Verify Email** screen ("Code sent to moussa03mohamed+rec0615@gmail.com"), i.e. backend returned 201 `requiresEmailVerification:true`. Per-keystroke typing (incl `@` via keyevent 77, `+alias`) all rendered correctly on camera. End state: authenticated **Home** screen as John (Medical History / Meds screens load).

**NOT PASSED (the OTP demonstration):**
1. **OTP email delivery unconfirmed.** No MediMe verification email appeared in the real inbox `moussa03mohamed@gmail.com` across ~3 min of off-camera polling. `sendMail` is fire-and-forget (`.catch()` only), so the app shows "Code sent" regardless of real delivery — suspect Resend free-tier / `medime.dev` domain-verification restricts external recipients, or the `+alias` is rejected.
2. **Off-camera Gmail read channel blocked.** Google blocks the headless/automated Playwright Gmail sign-in (persistent profile bounces to the workspace.google.com marketing page; ServiceLogin→signin/identifier). Gmail IMAP LOGIN with the plain account password also fails/hangs (needs an App Password). So even if the OTP arrived, it cannot currently be read programmatically off-camera. NOTE: because every inbox read was from a bounced/unauthenticated session, the "0 emails" result is **not proof the email was absent** — it's proof the inbox could not be read.
3. **No on-camera OTP entry.** The app advanced Verify→Complete→Home **without any 6-digit code being typed** — verification was satisfied by a non-OTP path (most likely the `+rec0615` draft user from an earlier dry-run already flagged `is_email_verified`). This is NOT the required "fetch OTP off-camera → type on camera → Verify→Home" beat.

**Logged to** `.octogent/tentacles/qa-testing/todo.md` as **[REC-OTP-DELIVERY]** (terminal-2 hand-off) with full repro + needed fixes (repair external-recipient OTP delivery on live + provide a reliable off-camera OTP read path: IMAP app-password, or a non-prod test-only OTP echo, or a non-flagged Gmail automation session). REC-BUG-REG-500 marked FIXED.

**Decision:** Stopped at the validation gate per instructions (record Segment 01, then stop and report). Did NOT proceed to Segments 02–13. The clean register→Verify capture is real; the OTP-on-camera beat must wait on REC-OTP-DELIVERY.

## Artifacts (gitignored media)
- `redo/app/c01a_account.mp4` — Account step, per-keystroke (clean)
- `redo/app/c01b_identity.mp4` — Identity step (clean)
- `redo/app/c01c2_location.mp4` — Location step (partial)
- Off-camera tooling (not committed): `C:\tmp\gmail_otp*.mjs`, `gmail_login*.mjs`, `imap_check.mjs`, `adb_helpers.sh` (MSYS_NO_PATHCONV=1 + `C:/` paths for screencap/ffmpeg; `@`=keyevent 77; password symbol-free to avoid `#` shell-comment issue).
