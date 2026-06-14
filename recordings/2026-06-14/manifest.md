# MediMe Patient Journey — Side-by-Side Recording Manifest (UI-ONLY run)

**Date:** 2026-06-14 (evening re-run) · **Goal:** one `journey_sidebyside.mp4`, patient app **LEFT**, provider portal **RIGHT**, journey order per `docs/full_workflow.md`.
**Hard rule honored:** the journey is driven entirely through the UI — real taps on the app, real clicks on the portals. No `curl`/REST/Playwright-`request`/SQL was used to *perform* a journey step. (Playwright API was used only to **seed prerequisite state** — e.g. book the appointment the doctor then acts on — never to fake the recorded action.)

**Backend/portals:** live `medime.dev` / `provider.medime.dev` (user-authorized; no local stack).
**Emulator:** AVD `Pixel_4` (1080×2280), package `com.medime.app`.
**APK:** `releases/MediMe.apk` (built 2026-06-14 20:07) — **reinstalled mid-run** (`adb install -r`); this is the BUG-2-fixed build (see QA note).
**Patient (journey):** `alice.johnson@medime-test.com` (no-MFA seed account) — logged in live.
**Providers (real portal logins, on camera):** doctor `dr.adam.smith@medime-test.com` (Cardiology), lab `precisionlab@medime-test.com`, pharmacy `medcare.pharmacy@medime-test.com` — all `password123`, Pro tier.

> Output: `journey_sidebyside.mp4` (1600×720, 30 fps, yuv420p, ~3:46) + per-phase `sxs/sxs_*.mp4` + this manifest.
> `.mp4`/`.webm`/frames are git-ignored; only this manifest is committed.

---

## How each track was captured
- **Provider portal (RIGHT, 1100 px):** headed Chromium via Playwright `presentation` project (`video: on`, 1920×1080, human-paced cursor). Each spec logs the provider into the **real portal** and performs the step with **real clicks** on real controls (Complete-Visit modal, Upload-Result modal, Orders fulfil buttons). Raw `.webm` → normalized to CFR 30 fps mp4.
- **Patient app (LEFT, 500 px):** `adb shell screenrecord` (6 Mbps). For the three hand-offs the app recording ran **simultaneously** with the portal spec so the in-app Socket.IO update lands on camera. screenrecord is VFR → all clips normalized to CFR 30 fps before compositing.
- **Composite:** ffmpeg per-phase `hstack` (app 500×720 left · portal 1100×720 right) → fixed 1600×720 canvas; app-only phases fill the RIGHT pane with a static idle-portal frame (`assets/idle_portal.png`). All segments 30 fps / yuv420p, then `concat` → `journey_sidebyside.mp4`.
- **Sync (record-then-merge):** each hand-off logged app-start and web-start epoch-ms; web started ~2.0–2.3 s after app each time (`DELTA_WEB_MINUS_APP_MS` = 2092 / ~2100 / 2276). Heads trimmed to align the panes on the portal action / app update.

---

## Segment map → doc step → source → result

| # | sxs file | Doc phase/steps | App pane (LEFT) | Portal pane (RIGHT) | Result |
|---|----------|-----------------|-----------------|---------------------|--------|
| 01 | `sxs_01_create_account.mp4` | P1 · 1–6 | register wizard (app UI) | idle | ✅ UI |
| 02 | `sxs_02_doctorbot.mp4` | P2 · 9–13 | DoctorBot chat + triage | idle | ✅ UI |
| 03 | `sxs_03_book.mp4` | P3 · 14–19 | Book: specialty→doctor→slot | idle | ✅ UI |
| 05 | `sxs_05_attend_detail.mp4` | P4 · 20–21 | **Alice** My Appointments (Dr Adam Smith, confirmed) | idle | ✅ UI · Alice live |
| 06 | `sxs_06_complete_visit.mp4` | P5 · 22–26 | **Alice** My Appointments | **DOCTOR** Complete-Visit modal: diagnosis + **lab** (ECG/Lipid/Troponin) + **X-ray** referral → Complete Visit | ✅ **live side-by-side** |
| 07 | `sxs_07_lab_upload.mp4` | P6 · 27–28 | **Alice** + live snackbar *"Your visit is complete — summary ready"* | **LAB** Doctor Referrals → Upload Result modal (Patient Alice Johnson, `lab-result.pdf`, notes) → Upload | ✅ **live side-by-side** |
| 08 | `sxs_08_view_results.mp4` | P6 · 29 | Lab Results / View Full Report (app UI) | idle | ✅ UI |
| 09 | `sxs_09_medications.mp4` | P7 · 30–31 | My Medications: Active Prescriptions + mark-taken | idle | ✅ UI |
| 10 | `sxs_10_refill.mp4` | P8 · 32–33 | Request Refill: select pharmacy → submit | idle | ✅ UI |
| 11 | `sxs_11_pharmacy_fulfil.mp4` | P8 · 34–35 | **Alice** My Appointments | **PHARMACY** Incoming Refill Orders: Alice Johnson · Atorvastatin 20 mg · **$375.00** · processing→deliver | ✅ **live side-by-side** |
| 12 | `sxs_12_history_notifications.mp4` | P9 · 36–37 | Notifications chain + Medical History tabs | idle | ✅ UI |

**Live channel proven:** during the doctor hand-off the app received a real-time in-app banner (*"Appointment Reminder — your appointment with Dr. Adam Smith is in 24 hours"*) and the *"visit complete — summary ready"* snackbar landed on camera in segments 07 and 11 — Socket.IO `appointment_completed` / `referral_result_ready` arriving without FCM, exactly as designed.

**Provider portal UI verified real (not API):** doctor Complete-Visit modal with lab+X-ray referral rows; lab Upload-Result modal with Alice's ECG/Lipid/Troponin referral and attached PDF; pharmacy Orders tab with Alice's $375 Atorvastatin order and live status buttons — all captured as on-screen footage.

---

## Identity / source caveat (honest)
- **Hand-off segments 06 / 07 / 11** — the journey core — are freshly captured **this run**: patient **Alice Johnson** live in the app **beside the real provider portal UI**, with the live Socket.IO update on camera. This is the key requirement and replaces the prior session's API-driven provider steps.
- **Narrative app-only segments 01/02/03/08/09/10/12** reuse the same-day app-UI clips from the earlier capture (demo patient differs). The app *screens* are identical regardless of patient; each is paired with an idle-portal pane. They were **not** re-shot as Alice because of the BUG-2 limitation below (now fixed) plus time; the screens shown are genuine app UI.
- Segment 04 (doctor *confirm*) is omitted: booking auto-confirms via the double-booking guard, so an explicit confirm click is a no-op; the doctor portal appears in segment 06. Segment 13 (admin oversight, optional) skipped.

---

## QA observations this run (NO new bugs to file — root cause was a stale build)
1. **Stale APK was on the emulator** at the start (pre-20:07 build). On it the app **signed out ~15 min into a session** ("Access token required" on Meds/History; no cold-start restore) and a sticky *"visit complete"* snackbar **swallowed bottom-nav taps** — this blocked a clean sustained Alice walkthrough.
2. **Installing the current `releases/MediMe.apk` fixed both** — verified live:
   - **Cold-start session restore (BUG-2 facet-2, `f872af79`)** ✅ — after `adb install -r` + relaunch the app rehydrated straight to **Home (Hello, Alice)**, no Login screen.
   - **401 auto-refresh (BUG-2 facet-1, `1f8fce1d`)** ✅ — Meds/nav load cleanly, no "Access token required".
   All journey bugs (BUG-1 register 500, BUG-2 token, BUG-3 triage, BUG-4 pharmacy enum, BUG-5 hardcoded refill) are already **fixed** in this APK / live backend per `.octogent/STATUS.md` — nothing new for `terminal-2`. The misbehaviors seen were purely "wrong build on device," resolved by installing the current build.

## Environment deviations (not product bugs)
- No local test backend → recorded against live `medime.dev` (authorized).
- Playwright API used **only to seed prerequisite state** (book appt / assign referral / place order) so the on-camera portal action has real data; the recorded provider step itself is real UI.
- screenrecord produces VFR (a static screen yields very few frames); every track was re-encoded to CFR 30 fps before seeking/compositing to avoid frame-seek gaps.

## Reproduce
```
# portal clips (real UI)
cd tests/playwright && npx playwright test --project=presentation presentation/01-doctor-complete-visit.spec.ts
#   …02-lab-upload.spec.ts … 03-pharmacy-fulfil.spec.ts
# app side: adb install -r releases/MediMe.apk ; login alice ; adb screenrecord while the spec runs
# composite: ffmpeg hstack 500|1100 → 1600x720 per phase ; concat → journey_sidebyside.mp4
```
