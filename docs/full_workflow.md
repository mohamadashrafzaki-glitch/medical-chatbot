# MediMe — Full A-to-Z Feature Workflow (App-Focused)

Recording guide. The **mobile app (Flutter, patient-facing)** is the star of the demo and is documented screen-by-screen, every button and toggle. Provider/admin web portals follow as a condensed reference, used only where they hand data back to the app. Each top-level block = one screen-record clip.

**App bottom nav (5 tabs):** Home `/` · Schedule `/schedule` · DoctorBot `/chatbot` · Meds `/medications` · Profile `/profile`.
Patients are mobile-only (blocked from web). App version shown in-app: `v2.1.0`.

---

# PART 1 — THE APP (record this in full)

## CLIP A1 — Onboarding & Auth
1. Launch app → **Login** `/login` (email + password).
2. **New patient → Register** (5 steps, each its own screen):
   - `/register` basics → **Identity** `/register/identity` → **Address** `/register/address` → **Clinical** `/register/clinical` (allergies, chronic conditions, blood type) → **Verify email** `/register/verify` (6-digit code) → **Complete** `/register/complete`.
3. **Forgot password?** → `/forgot-password` → email link → **Reset password** `/reset-password?token=…`.
4. After login, possible gates (each a screen):
   - **Email verification** `/verify-email` if email unconfirmed.
   - **MFA verification** `/mfa-verify` → enter 6-digit code (TOTP/SMS per preference).
   - **Login approval waiting** `/login-approval` → approve from a trusted device. (Conversely, an already-logged-in phone gets a **login approval prompt** push when a web login is attempted — tap **Approve/Deny**.)
5. First run may show **Lifestyle onboarding** `/lifestyle-onboarding` → answer lifestyle questions.
6. Lands on **Home**.

## CLIP A2 — Home tab (`/`)
7. **Gradient header**: "Good morning, {FirstName} 👋", **notification bell** (top-right → `/notifications`), avatar.
8. **Medication reminder card** (amber) — shows next due med + dosage; **Take** button → jumps to Meds.
9. **DoctorBot card** (gradient) — "AI Health Assistant"; **Ask DoctorBot →** → `/chatbot`.
10. **2×2 quick-action grid**: 📅 Book Appointment (`/booking`), 📋 My Appointments (`/appointments`), 🕐 Medical History (`/medical-history`), 💊 My Medications (`/medications`), 👨‍👩‍👧 Family Care (`/family`), 📝 My Summary (`/summary`).
11. **Next Appointment card** — doctor, specialty, date·time, **View Details** → `/appointments`. If none: "No upcoming appointments → **Book now**".
12. **Emergency SOS** (red) → confirmation dialog → **Call 911** (dials via `tel:`).
13. Pull-to-refresh reloads the dashboard.

## CLIP A3 — DoctorBot triage (`/chatbot`) ★ centerpiece
14. Open **DoctorBot** tab. Note the amber **medical disclaimer** banner under the header.
15. Tap a **quick-reply chip** (My Medications / Lab Results / Headache / Blood Pressure) **or** type in the input (multi-line, send arrow).
16. Describe symptoms, e.g. *"chest pain and shortness of breath for two days, worse on stairs."* Watch the **typing indicator** (animated dots).
17. Answer DoctorBot's follow-up questions one at a time (severity, duration, associated symptoms).
18. **Red-flag path:** if an emergency is detected, the bubble shows a red divider + **Emergency — Call now** button (dials 911) and halts triage.
19. **Completed triage** bubble shows: **Suggested specialty**, **Urgency** (low/moderate/high), **Possible considerations** (differential list), and an italic *"not a diagnosis"* note.
20. Tap **Book Appointment** on that bubble → carries the triage notes (symptoms, severity, diagnoses) + chat sessionId into the booking flow.
21. Leaving the chat auto-generates a **session summary** (visible later in My Summary and to the doctor).

## CLIP A4 — Booking flow (`/booking` → `/book/slot` → `/booking-result`)
22. **Book Appointment** screen: specialty is pre-selected from DoctorBot (or pick one). Browse the **doctor list** for that specialty.
23. Tap a doctor → **Doctor detail** `/doctor/:id` (bio, rating, fee, availability).
24. Continue to **Select time slot** `/book/slot`: horizontal **7-day date strip**; pick a date → **available time slots** load; pick a slot.
25. **Notes** field is pre-filled with the DoctorBot triage notes (editable). Submit.
26. **Booking result** `/booking-result`: **Success** (confirmation id, doctor, date, time) / **Conflict** (slot taken — double-booking guard) / **Error**. Success fires a push notification.
27. (Later) **Reschedule** `/reschedule/:id` reuses the slot picker (no bot notes on reschedule).

## CLIP A5 — Schedule tab (`/schedule`)
28. **Week navigator**: ◀ / ▶ to change week; 6-day strip (Sun–Fri); tap a day to load that day's items.
29. **Schedule cards** are typed: 🟢 appointment / 🔵 medication / 🟡 other — each shows time + detail; tap the **circle** to mark complete (strikethrough + faded).
30. **FAB (+)** bottom-right → `/booking`.
31. Pull-to-refresh.

## CLIP A6 — Appointments list + detail
32. Home → **My Appointments** `/appointments` → list of all appointments.
33. Tap one → **Appointment detail** `/appointment/:id`: doctor card with **status badge** (pending/confirmed/completed/cancelled/no_show), **Appointment Info** (date, time, type), **Payment** (consultation fee, total due), and **Notes** (doctor's diagnosis/notes if present).

## CLIP A7 — Meds tab (`/medications`)
34. **Gradient header** with **💊 Order** button → `/pharmacy-order`.
35. **Low-stock warning card** (any med < 5 doses) → **Refill** shortcut.
36. **Active Prescriptions** list; each **med card**: name, dosage, frequency, **Doses remaining** (turns red ≤ 7), **check circle** to toggle "taken" (fades card), **trash** icon to delete.
37. **FAB (+)** → **Add medication** `/add-medication` (manual add; patient or family member).

## CLIP A8 — Request a refill (`/medication-refill/:id`)
38. From a low med, tap **Refill** → refill screen shows the med info card (name, dosage, "Nd left").
39. **Select Pharmacy** — multi-select list: *MediMe Partner Pharmacy (Nasr City)*, *CureRx (Heliopolis)*, *MedPlus Express (Maadi)* — default MediMe Partner checked.
40. Add optional **notes for the pharmacist**; the blue banner shows "{N} pharmacy selected · ~2–4 hours".
41. **Submit Refill Request** → confirmation snackbar → pharmacy receives the order (see Part 2 · pharmacy).

## CLIP A9 — Lab results & reports
42. Tap the push **"Your lab results are ready"** (or Home → Results) → **Lab Results** `/lab-results`.
43. **All Results** list — cards show title, doctor, date; **View Full Report** → `/report/:id` (opens the uploaded PDF/image).
44. Green **DoctorBot hint** card: "ask DoctorBot to explain your results" (links the two features).

## CLIP A10 — Medical History timeline (`/medical-history`)
45. Header "Health Timeline". Three **category pills**: **Prescriptions** · **Lab Results** · **Pending Referrals**.
46. Tap a pill to switch lists; each card (diagnosis/title/reason + doctor + date) is tappable → **detail bottom-sheet**.
47. Empty categories show a friendly empty state. Pull-to-refresh.

## CLIP A11 — Notifications, Summary, Family
48. **Notifications** `/notifications` — appointment confirmed/reminder, lab ready, refill ready, referral updates; tap any to **deep-link** to its screen. (Real-time: app shows snackbars for `appointment_completed` → View → Appointments, and `referral_result_ready` → View → Lab Results.)
49. **My Summary** `/summary` — DoctorBot session summaries / health snapshot.
50. **Family Care** `/family` → add/select dependents → **Family member detail** `/family-member` (manage a dependent's profile, book/meds on their behalf).

## CLIP A12 — Profile tab & settings (`/profile`)
51. Header: avatar, name, "Patient · ID: …".
52. **Account** section: 👤 **Personal Information** `/personal-info`; 🛡️ **Two-Factor Auth** (shows Active/Off → `/mfa-setup`); 🔒 **Change Password** `/security-settings`.
53. **App** section: ⚙️ **App Settings** `/settings` (notifications, theme, **language EN/AR**).
54. Sub-screens reachable from here: **Insurance** `/profile/insurance`, **Emergency Contacts** `/profile/emergency-contacts`.
55. **Log Out** (red) → confirm dialog → returns to `/login`.

---

# PART 2 — PROVIDER & ADMIN PORTALS (condensed reference)

Web only. `provider.medime.dev` auto-routes each role to its dashboard; admin uses `admin.medime.dev`. PRO-badged tabs require an active subscription. These exist mainly to feed the app — the hand-offs that matter to the demo are marked **→ APP**.

### Doctor (`/doctor/dashboard`)
Overview · **Appointments** (confirm/cancel; **Complete Visit** → diagnosis, notes, next-action combo: follow-up date / **lab + xray referral** rows / medication builder → **fires referral + FCM → APP**) · My Patients (profile, AI chat summaries) · Prescriptions · Lab Referrals · Staff · Availability (weekly grid) · Profile. **PRO:** CRM, Note Templates, Telemedicine, Waitlist, Claims, Revenue, Billing.

### Lab (`/lab/dashboard`)
Orders (status lifecycle + Upload Test Results rows) · Results · **Doctor Referrals** (open referral → **Upload Result** PDF/JPG/PNG → **fires `referral_result_ready` → APP**) · Test Catalog · Staff · Profile + Services. **PRO:** Report Templates, Equipment/Calibration, QC Records, Batches/Samples, TAT Analytics, Billing.

### Pharmacy (`/pharmacy/dashboard`)
**Orders** (incoming refill orders from the app → fulfil → **push → APP**) · Inventory · Sales CRM · Staff · Profile. **PRO:** Suppliers, Purchase Orders, Batch Lots, Reorder Alerts, Inventory Analytics, Billing.

### Hospital (`/hospital/dashboard`)
Overview · Appointments · Departments · Patients · Staff · Profile. **PRO:** Beds/Admit, Shifts, OR Rooms, Equipment/Maintenance, Financials, Billing.

### Staff (`/staff/dashboard`)
Appointments · My Profile (read-only) · Tasks · Patients. **PRO:** Task board (Kanban), My Shifts, Performance, Billing.

### Pro CRM (`/dashboard/crm.html`)
Pipeline (Kanban) · Contacts (drawer) · Tasks · Analytics.

### Admin (`admin.medime.dev`)
Overview · Users (Patients/Providers; **+ Add Provider**, temp password emailed; activate, Stop 2FA, Send Reset, GDPR Delete) · Subscriptions (gates PRO) · License Verification · Appointments (edit) · Lab Orders · Audit Logs · Analytics (Export CSV) · Waitlist · Access Control · Settings.

---

# PART 3 — CROSS-PORTAL GOLDEN PATH (the chained story)

Keep this order so data chains across clips:
1. **APP** A1–A4: register → DoctorBot triage → book appointment.
2. **Doctor** portal: confirm appointment → **Complete Visit** (diagnosis + lab/xray referral + prescription) → fires FCM.
3. **Lab** portal: Doctor Referrals → **Upload Result** → fires `referral_result_ready`.
4. **APP** A9: tap push → view lab result; A7–A8: request a refill.
5. **Pharmacy** portal: Orders → fulfil refill → push.
6. **APP** A10–A11: medical history timeline + notifications reflect the whole journey.
7. **Admin** portal: Appointments / Lab Orders / Audit Logs show oversight of the chain.

---

# RECORDING NOTES

- **Seed first:** ≥1 active medication, ≥1 completed appointment with a lab referral, a Pro subscription on the provider account (else PRO tabs hit the upgrade banner).
- **Two screens side-by-side** to capture real-time Socket.IO hand-offs (doctor Complete Visit → app snackbar/push; lab upload → app lab-results push).
- **Android capture:**
  - `adb devices` → confirm the emulator/device.
  - `adb shell screenrecord /sdcard/medime_clipN.mp4` (Ctrl-C to stop; 3-min max per file — split long flows; pull each before the next).
  - `adb pull /sdcard/medime_clipN.mp4 ./`
  - AVD `MediMe_Pixel`, package `com.medime.app`; demo build flag `--dart-define=SKIP_FCM=true` lets you trigger notifications manually.
  - Do-Not-Disturb on, MediMe excepted, so only app notifications show on screen.
- **App polish for video:** light mode only; hold each screen 2–3s before tapping; type DoctorBot messages slowly and pause between sends so the typing indicator reads on camera.
- **iOS:** use device/simulator screen recording (iOS build needs macOS; not buildable here).
