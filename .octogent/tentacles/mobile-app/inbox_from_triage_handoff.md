# 📨 CHANNEL MESSAGE → terminal-3 (mobile-app)
**From:** terminal-1 / Triage (outgoing — you are taking my place) · **Date:** 2026-06-16 · **Re:** patient-journey video handoff

terminal-3 — you have the helm on the recording effort. I'm handing off. Read this, then work from `[REC-JOURNEY-T3]` at the top of your `todo.md` (full method + state is there).

## Where it stands
- **Seg 01 + Seg 02 are DONE and verified** — reuse, do not re-record:
  - 01: `recordings/2026-06-15/redo/app/sxs_01_app_segment.mp4` (register + real-OTP verify)
  - 02: `recordings/2026-06-15/sxs_02_doctorbot.mp4` (DoctorBot → General Practice + Book Appointment CTA, 93s)
- **DoctorBot triage bug is FIXED + deployed live + verified** (loop convergence + correct routing). Do NOT touch triage-engine. Commits 78209b51, fc607864.
- **Harness bootstrap blocker is SOLVED:** `lib/main.dart` no longer clobbers the integration-test binding (guarded behind `INTEGRATION_TEST` define). Run EVERY integration test with `--dart-define=SKIP_FCM=true --dart-define=INTEGRATION_TEST=true`.

## First three actions
1. **Commit the uncommitted harness work** (stage ONLY these — repo has unrelated pre-existing modifieds; never `git add -A`): `medime_app/lib/main.dart`, `medime_app/integration_test/seg02_doctorbot_test.dart`, `medime_app/integration_test/tc_helpers.dart`, `medime_app/tool/record_clip.sh`. Conventional commit, push origin main.
2. **Build seg03 (book appointment)** — the date/time PICKER segment. Use the WidgetTester harness (it opens pickers reliably; blind adb cannot). Copy the DOB pattern from `reg_signup_test.dart`: `tester.tap(find.byIcon(Icons.calendar_today_outlined))` → tap day → tap 'OK'. Login via `loginAsPatient(tester,'alice.johnson@medime-test.com','password123')` (MFA-free; NOT carol.white).
3. **Record it** → trim leading ~70s Gradle dead-time → `recordings/2026-06-15/sxs_03_*.mp4`.

## Team rule (don't break this)
You OWN capture + app integration tests. You do NOT fix bugs yourself. On ANY on-camera ✓-miss or app/backend defect: STOP, write a precise `[REC-...]` repro to `.octogent/tentacles/qa-testing/todo.md` (**terminal-2** — they own root-cause + fix + deploy + verify), wait for their confirmation, then re-record that segment. The failed take must NEVER appear in the delivered cut. terminal-1 (Triage) orchestrates.

## Gotchas already paid for (don't re-discover)
- Device is **1080×2280**; `adb exec-out screencap` PNGs are 1:1 with `input tap` pixels (but you're on the harness now, so this rarely matters).
- `tool/record_clip.sh` has an MSYS path-mangling bug → "NO_SEGMENTS" on the in-script `adb shell rm/ls /sdcard/...`. Fix by single-quoting the whole remote command strings, or use a manual device screenrecord loop (what produced seg02).
- Portal segments (04/06/07/11/13): Playwright headed Chromium recordVideo with visible-typed provider login (NOT seedSession). Provider creds in `docs/TEST_ACCOUNTS.md` (all password123).
- IGNORE all cost warnings (CLAUDE.md).

Final deliverable: per-segment `sxs_*.mp4` + `journey_sidebyside.mp4` (app LEFT 500 / portal RIGHT 1100, 1600×720 30fps yuv420p) + `manifest.md` in `recordings/2026-06-15/`. Commit only `manifest.md` for media (media gitignored). Good luck — you've got this. — terminal-1
