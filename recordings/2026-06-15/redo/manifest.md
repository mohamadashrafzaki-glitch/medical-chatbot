# MediMe Patient Journey — Side-by-Side Re-Recording (UI-ONLY) — 2026-06-15 (redo/ run B)

**Output target:** `journey_sidebyside.mp4` — patient app LEFT (500px) | provider portal RIGHT (1100px), 1600×720 30fps yuv420p.
**Patient (this run):** John Doe — fresh live registration, email `moussa03mohamed+rec0615c@gmail.com` (delivers to moussa03mohamed@gmail.com), password `Patient2026` (symbol-free, on-camera-safe). NOTE: `+rec0615b` was attempted first but it had ALREADY been registered+verified in an earlier take, so re-registering it hit the backend "already verified → issue tokens" branch (auth.routes.js L157) and auto-logged-in with NO OTP screen requiring input — so the protagonist alias was switched to the genuinely-fresh `+rec0615c`, which produced a real code-required Verify screen.
**Hard rule honored:** every step driven through the real UI — real adb taps/typing on the app (char-by-char ~80ms; `@` via keyevent 77; phone digits via keyevent 7-16 to satisfy IntlPhoneField). No SQL/curl to perform any recorded action.
**Backend/portals:** live medime.dev / provider.medime.dev / admin.medime.dev. **Emulator:** AVD Pixel_4 (1080×2280), com.medime.app, releases/MediMe.apk.

> Media (.mp4/.png) git-ignored; only this manifest is committed.

---

## Segment map → source → result

| # | clip | App pane | Result |
|---|------|----------|--------|
| 01 (full) | app/sxs_01_app_segment.mp4 | = c01a_register_c.mp4 + c01b_verify.mp4 (concatenated) | ✅ **CLEAN on camera, REAL OTP** |
| 01 CLIP A | app/c01a_register_c.mp4 | Launcher → MediMe → Login → Register wizard Steps 1-4 (every keystroke) → **Complete Registration → Verify-Email screen** ("Code sent to ...+rec0615c@gmail.com") | ✅ CLEAN on camera. Genuine code-required Verify reached; real OTP email sent. |
| 01 CLIP B | app/c01b_verify.mp4 | Verify screen → typed relayed 6-digit OTP **`102848`** digit-by-digit ON CAMERA → auto-submit → **Welcome/account-ready Complete screen** (✓ Email verified · 🔒 Identity secured · 📅 Health profile saved) → **Go to Home** → Home ("Good morning, Hello John 👋" + DoctorBot card + 4 quick-action cards) | ✅ CLEAN on camera. OTP verified, landed Home. |
| 02-13 | — | DoctorBot, Book, sign-out/in, portal hand-offs, meds, refill, history, admin | ⏳ NOT STARTED (checkpoint stop after Segment 01) |

### Segment 01 CLIP A — verified beats (all shown succeeding on camera)
- Device Home (launcher) → app drawer → tap MediMe → **Login screen** (Welcome back / Email / Password / Sign In / Create Account).
- Tap **Create Account** → **Step 1 of 4 · Account Setup** (4-dot progress).
- First Name `John`, Last Name `Doe`, Email `moussa03mohamed+rec0615b@gmail.com` (char-by-char, `@` via keyevent 77).
- Password `Patient2026` → **strength bar fills green** ("Good — add a symbol for maximum strength"); Confirm `Patient2026` (matches). → Continue.
- **Step 2 of 4 · Identity**: Country dropdown → **+20 Egypt**; DOB picker → **15 / 01 / 2001** (OK); Biological Sex → **Male** (highlights); Phone `1002003040` (10/10 valid, via keyevent digits); ID Type dropdown → **National ID**; ID Number `29801150123456` (AES-256 ENCRYPTED banner). → Continue.
- **Step 3 of 4 · Location & Emergency**: Street `123 Main Street, Apt 4B`; Country dropdown → **Egypt**; City dropdown → **Cairo**. (Emergency Contact = Optional; OMITTED — see ✓-miss EC-PHONE below.) → Continue.
- **Step 4 of 4 · Health Profile** (AES-256 banner): Blood Type **O+** (highlights); Height `170` (cm); Weight `70` (kg); Chronic Conditions → **Asthma** (highlights); Known Allergies → **Penicillin** (highlights); Occupation dropdown → **Healthcare**; **both consent checkboxes ticked**. → **Complete Registration**.
- → spinner → **Verify Your Email** screen: "Code sent to moussa03mohamed+rec0615b@gmail.com", 6-digit input, Verify Code button, Resend timer. The alias is a genuine unverified email (NO auto-verify anomaly — a real code is required).

---

## ✓-misses logged to octogent Terminal 2 (.octogent/tentacles/qa-testing/todo.md)
- **REC-BUG-EC-PHONE-INTLFIELD** — Register Step 3 Emergency-Contact "Phone Number" (IntlPhoneField) corrupts on any programmatic digit input (both `adb input text` and real keyevent digits) → renders `+1+1+1+1+1+1` (12/10, "Invalid Mobile Number"); won't clear via backspace; Remove→Re-add does not reset state. The Step-2 MAIN phone field works fine with keyevent digits. Recorder workaround: Emergency Contact is Optional → omitted (Jane Doe/Spouse/phone NOT shown). file: register_address_page.dart.
- **REC-NOTE (env)** — never send keyevent 4 (BACK) to dismiss the soft keyboard: when no IME is up it back-navigates out of the app and `am start` resets the 4-step wizard (no draft persistence). Safe dismiss = tap a neutral header/gradient area. (Caused two earlier discarded takes.)

## OTP beat — confirmed
- Alias used (final): `moussa03mohamed+rec0615c@gmail.com` (genuinely fresh → real code-required Verify).
- Relayed code (human → c:\tmp\otp.txt): **102848**. Typed digit-by-digit ON CAMERA into the 6-digit field; app auto-submitted on the 6th digit; verification succeeded; advanced to the account-ready Complete screen → Go to Home → Home greeting. Verify→Home succeeded with the real relayed code.
- Auto-verify anomaly observed (and explained): a previously-registered+verified alias (`+rec0615b`) re-registers straight into a logged-in session with no code prompt (auth.routes.js L157 "already verified → issue tokens"). Only a never-before-used alias yields the genuine code-entry flow. Logged to terminal-2.

## Honest scope note
This run produced a CLEAN, on-camera **Segment 01 with the real OTP** (fresh `+rec0615c` registration → genuine Verify → relayed code `102848` typed on camera → Home), which the prior 2026-06-14 run could not achieve (that run dead-ended at Complete=500 / no inbox / login-as-existing shortcut). **Segments 02-13 NOT recorded** — stopped at this coherent checkpoint after delivering the prioritized Segment-01 real-OTP beat (high session cost; segments 02-13 + portal dual-capture + compositing remain). The optional emergency contact (Step 3) was omitted due to the IntlPhoneField bug (REC-BUG-EC-PHONE-INTLFIELD, logged to terminal-2).
