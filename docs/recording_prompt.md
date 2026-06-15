# Task: Record the MediMe journey — CLICK-BY-CLICK, side-by-side, UI ONLY

Do the journey by hand through the UI, in order. Two recordings (app + portal) → composite side-by-side (**app LEFT, portal RIGHT**) → one `journey_sidebyside.mp4`. Each line is one atomic action; "✓" = what must appear before moving on. Hold each screen ~2s.

## Setup
- **AVD `pixel_4`** headed; `adb install -r releases\MediMe.apk` (`com.medime.app`).
- Portals: `provider.medime.dev` (doctor/lab/pharmacy) + `admin.medime.dev`. Creds in root `.env`.
- Seed via UI: doctor/lab/pharmacy (Pro subscription); register the patient live; medication must have a **price**.
- **UI ONLY** — never call API/curl/SQL to perform a step. A "✓" that doesn't happen → **report to `octogent Terminal 2`** and do NOT skip (see *Show every step in full* below).
- **Capture:** app `adb shell screenrecord --bit-rate 6000000 /sdcard/<clip>.mp4`; portal headed Chromium + Playwright `recordVideo` (1280×720). Run both for segments 06/07/11.
- **Composite:** sync via a visible tap/click + start epoch-ms (`delta=T_web−T_app`, `-ss` trim earlier head); hstack 1600×720 (app 500 L / portal 1100 R), 30fps, yuv420p; `concat` → final.

## Typing — SHOW EVERY KEYSTROKE (applies to every "type" step below)
- **Never paste or instant-fill.** Type character-by-character so the text visibly appears on camera, with the input focused and the keyboard up.
- **App:** make sure the on-screen soft keyboard is visible, then type slowly (~80 ms/char). If scripting via adb, send one character at a time and sleep between them, e.g.:
  ```
  for /f %c in (...) do ( adb shell input text "%c" & ping -n 1 127.0.0.1 >nul )   :: ~per-char delay
  ```
  or a per-char loop with `sleep 0.08` (use `%s` for a space) so the field fills letter by letter.
- **Portal (Playwright):** use `locator.pressSequentially(text, { delay: 80 })` (or `type(..., { delay: 80 })`) — **never `fill()` or clipboard paste** — and keep the caret in view.
- **DoctorBot messages and the doctor's diagnosis/notes:** type extra slowly and pause ~1s between sentences so the typing indicator and the composing text read clearly on camera.

## Show every step in full — NEVER SKIP
- **Record each numbered step's entire process on camera** — every tap, dropdown, keystroke, scroll, modal open/close, and the resulting screen. Do not fast-forward, cut, jump ahead, or collapse multiple steps into one.
- **No step is optional for the recording.** Even steps marked "(Optional)" must be performed and shown.
- **On any failure (a "✓" that doesn't happen): do NOT skip and do NOT move on.**
  1. Keep recording and capture the full failed attempt.
  2. **Report it to `octogent Terminal 2`** (segment + step number, expected vs actual, `adb logcat` / browser-console logs, screenshot/timestamp).
  3. Retry the **same** step and only advance once its "✓" passes.
  4. If it cannot be made to pass, **stop and flag it** — never silently skip or fake it with an API call.
- The final video must contain every segment and every step in sequence, uncut.

---

# SEGMENT 01 · Create account — APP

### 01a — Account (Step 1 of 4)
1. Tap the MediMe icon. ✓ Login screen (Email, Password, **Sign in**, **Register**).
2. Tap **Register**. ✓ "Create account" · "Step 1 of 4 · Account Setup" · 4-dot progress.
3. Tap **First Name** → slowly type `John`.
4. Tap **Last Name** → slowly type `Doe`.
5. Tap **Email** → slowly type the patient email.
6. Tap **Password** → slowly type a password (≥8 chars + a number). ✓ strength bar fills as you type.
7. Tap **Confirm Password** → slowly re-type it.
8. Tap **Continue**. ✓ advances to Identity.

### 01b — Identity (Step 2 of 4)
9. ✓ "Your Identity" · "Step 2 of 4 · Identity".
10. Tap the **Country** dropdown → choose a country (e.g. `+1 United States`).
11. Tap **Date of Birth** → in the date picker pick a date → **OK**. ✓ field shows DD / MM / YYYY.
12. Tap **Biological Sex** → tap **Male** (or Female / Other). ✓ button highlights.
13. Tap **Phone Number** → slowly type the number (country code prefilled).
14. Tap the **ID Type** dropdown → choose **National ID** (or Passport / Driver's License).
15. Tap **ID Number** → slowly type the id (≥4 chars).
16. Tap **Continue**. ✓ advances to Location.

### 01c — Location & Emergency (Step 3 of 4)
17. ✓ "Location & Emergency" · "Step 3 of 4 · Location".
18. Tap **Street Address** → slowly type `123 Main Street, Apt 4B`.
19. Tap the **Country** dropdown → select a country.
20. Tap the **City** dropdown (now enabled) → select a city.
21. (Optional) tap **+ Add Emergency Contact** → slowly fill **Contact Name**, pick **Relationship**, type **Phone**.
22. Tap **Continue**. ✓ advances to Health Profile. (Or tap **Skip**.)

### 01d — Health Profile (Step 4 of 4)
23. ✓ "Health Profile" · "Step 4 of 4" · AES-256 encryption banner.
24. Under **Blood Type**, tap a chip (e.g. **O+**). ✓ chip highlights.
25. Tap **Height** → slowly type `170` (toggle cm/ft if needed).
26. Tap **Weight** → slowly type `70` (toggle kg/lbs if needed).
27. Under **Chronic Conditions**, tap a chip (e.g. **Asthma**) — or **Add** to type one.
28. Under **Known Allergies**, tap a chip (e.g. **Penicillin**) — or **Add**.
29. Tap the **Occupation** dropdown → choose a category.
30. Confirm both **consent checkboxes** are ticked (they default on).
31. Tap **Complete Registration**. ✓ spinner, then the Verify screen (or Home if no verification).

### 01e — Verify email
32. ✓ verify screen with a 6-digit code input.
33. Slowly type the **6-digit code** → tap **Verify**. ✓ advances to Complete.

### 01f — Complete
34. ✓ "Complete" screen → tap **Go to Home**. ✓ **Home** (greeting, med-reminder card, DoctorBot card, quick actions). (If a Lifestyle screen shows, finish it; if 2FA, enter the MFA code.)

---

# SEGMENT 02 · DoctorBot triage — APP  (book via the bot — do NOT use Home's Book shortcut)
35. Tap the **DoctorBot** tab (chat icon, bottom nav). ✓ chat + amber disclaimer + quick-reply chips.
36. Tap the message field → **slowly** type: `chest pain and shortness of breath for two days, worse on stairs`.
37. Tap **send** (up-arrow). ✓ your bubble → typing dots → DoctorBot's follow-up question.
38. **Slowly** type your answer → **send**. Repeat for each follow-up (severity, duration, related symptoms), pausing between.
39. ✓ the **triage result** bubble (suggested specialty, urgency, considerations, "not a diagnosis").
40. Tap **Book Appointment** **inside that bubble** (carries the chat session into the booking). ✓ Book screen opens on the suggested specialty.

# SEGMENT 03 · Book appointment — APP
41. ✓ Book screen, specialty pre-selected, doctor list.
42. Tap a **doctor** card. ✓ doctor profile (bio, rating, fee).
43. Tap **Book / Select time**. ✓ date strip + slots.
44. Tap a **date** chip. ✓ time slots load.
45. Tap a **time slot**. (Notes pre-filled from DoctorBot.)
46. Tap **Confirm**. ✓ **Booking Confirmed** (confirmation id, doctor, date, time).
47. Tap the **Schedule** tab. ✓ the appointment on the calendar.

# SEGMENT 04 · Doctor confirms — PORTAL/doctor
48. Browser → `provider.medime.dev`. ✓ login.
49. Click **Email** → slowly type doctor email.
50. Click **Password** → slowly type the password.
51. Click **Sign in**. ✓ /doctor/dashboard → Overview.
52. Click **Appointments** (sidebar). ✓ table: Patient · Date · Time · Type · Fee · Status · Actions.
53. Click the **Pending** filter tab. ✓ the patient's row.
54. In that row, set status **Confirmed**. ✓ status badge → **Confirmed** + toast.

# SEGMENT 05 · Patient attends — APP
55. App → Appointments → tap the appointment. ✓ detail (doctor, date/time, fee, status Confirmed).

# SEGMENT 06 · Complete Visit — PORTAL/doctor + APP (record BOTH)
56. Doctor: Appointments → the row → **Complete Visit**. ✓ modal.
57. Click **Diagnosis** → slowly type a diagnosis.
58. Click **Clinical Notes** → slowly type notes.
59. Tick **Medication / Prescription**. ✓ medication builder → add drug, dose, frequency, **price**.
60. Tick **Lab / X-Ray Referral** → click **+ Add Referral** → choose **Lab**, **Type=lab**, slowly type **Tests** (ECG, Lipid Panel). (Add a 2nd row Type=xray if desired.)
61. Click **Complete Visit**. ✓ portal: modal closes, appointment → **Completed**; **Lab Referrals** tab lists it (Order # · Patient · Lab · Tests · **pending**) + toast. ✓ app: **"visit complete"** snackbar; detail shows diagnosis/meds/referral.

# SEGMENT 07 · Lab uploads result — PORTAL/lab + APP (record BOTH)
62. New context → `provider.medime.dev` → sign in as **lab** (slow-type creds). ✓ /lab/dashboard → Orders.
63. Click **Doctor Referrals**. ✓ stat cards **Awaiting Upload** / **Uploaded** + table; new referral in Awaiting Upload.
64. In the referral row, click **Upload**. ✓ Upload-Result modal with a drop zone.
65. Click **browse** (or drag) → pick a result PDF/JPG/PNG.
66. Click **Notes** → slowly type a note.
67. Click **Upload Result**. ✓ portal: row → **Uploaded**, Awaiting −1 / Uploaded +1, toast; Results tab lists it. ✓ app: **"results ready"** notification.

# SEGMENT 08 · View results — APP
68. Tap the results notification (or Home → Results). ✓ Lab Results, item **Uploaded**.
69. Tap the result → tap **View Full Report**. ✓ the uploaded PDF/image.

# SEGMENT 09 · Medications — APP
70. Tap **Meds** tab. ✓ **Active Prescriptions** with the prescribed med.
71. Tap the med card → tap the **check circle** to mark taken. ✓ circle fills.

# SEGMENT 10 · Request a refill — APP
72. On Meds, the low-stock med → tap **Refill**. ✓ Request-Refill screen + live pharmacy list.
73. Tap a **pharmacy** to select. ✓ marked selected.
74. Tap **Submit Refill Request**. ✓ confirmation; back to Meds.

# SEGMENT 11 · Pharmacy fulfils — PORTAL/pharmacy + APP (record BOTH)
75. New context → `provider.medime.dev` → sign in as **pharmacy** (slow-type creds). ✓ /pharmacy/dashboard → Orders (Pending/Fulfilled cards).
76. Find the refill order (✓ row: Order # · Patient · Items · Total · **Pending**).
77. In the row, advance status to **fulfilled / ready**. ✓ portal: status updates, counts adjust. ✓ app: **"refill ready"** notification.

# SEGMENT 12 · History + notifications — APP
78. Home → **Medical History**. ✓ pills Prescriptions / Lab Results / Pending Referrals.
79. Tap **Prescriptions** ✓ entry · 80. Tap **Lab Results** ✓ entry · 81. Tap **Pending Referrals** ✓ entry.
82. Tap the **bell** (Notifications). ✓ full chain (booked → confirmed → visit complete → results ready → refill ready).

# SEGMENT 13 · Admin oversight — PORTAL/admin (optional)
83. `admin.medime.dev` → sign in as **admin** (slow-type creds). ✓ Overview cards.
84. **Appointments** → open the row's **Edit** modal. ✓ modal.
85. **Lab Orders** → click status pills. ✓ order under its status.
86. **Audit Logs**. ✓ rows (Time · User · Action · Resource · IP) for confirm/complete-visit/upload/refill.

---

## Output / Done
`journey_sidebyside.mp4` + per-segment `sxs_*.mp4` + `manifest.md` (segment → steps → pass/fail → sync delta) in `recordings/<YYYY-MM-DD>/`. Gitignore media; commit only `manifest.md`. Recording only — no code, no deploy. **Never skip a step** — every step's full process must be on camera, uncut; any "✓" mismatch → **report to `octogent Terminal 2`**, then retry the same step until it passes.
