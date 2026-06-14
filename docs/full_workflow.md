# MediMe — Full A-to-Z Feature Workflow (All Platforms)

Recording guide. Each **PORTAL** block = one screen-record clip. Steps are numbered continuously inside the master golden path so cross-portal hand-offs line up. The per-portal reference sections list **every** tab and action so nothing is missed.

- **Provider portals** (doctor / lab / pharmacy / hospital / staff): `provider.medime.dev` → role auto-routes to its dashboard.
- **Admin portal**: `admin.medime.dev` (separate host; admin role only).
- **Patient app**: Flutter mobile app (patients are blocked from web — mobile only).
- **Pro features** are gated by subscription. Sidebar items with a teal **PRO** badge only work on Pro accounts.

---

## ACCOUNTS — who creates whom (record first)

- Patients self-register in the **mobile app**.
- Providers are **invite-only**: the Admin creates the account, a temp password is auto-emailed. (`sales@medime.dev` for invites.)
- Entity staff are created by their parent provider (doctor/lab/pharmacy/hospital) from the Staff tab, or by Admin from the user detail panel.

---

# MASTER GOLDEN PATH (end-to-end, cross-portal)

This is the realistic demo: a patient is triaged, books, is seen, gets a referral + prescription, the lab and pharmacy fulfil, and the patient sees everything back in the app. Record portal-by-portal but keep this order so the data chains.

## CLIP 1 — APP (mobile): Patient onboarding + triage + booking
1. Launch the MediMe app → **Login** screen.
2. New patient: tap **Register** → step through **Identity** → **Address** → **Clinical** (allergies, chronic conditions, blood type) → **Verify email** (6-digit code) → **Complete**. Returning patient: enter email + password → **Sign In**.
3. If 2FA enabled → **MFA verification** screen → enter 6-digit code. If "approve on another device" is on → **Login approval waiting** screen until approved.
4. Land on **Home** tab (`/`): greeting, Active Medications, Upcoming Appointments, Recent Medical History, Quick Actions, Emergency SOS.
5. (First run) complete **Lifestyle onboarding** if prompted.
6. Tap **DoctorBot** tab (3rd, `/chatbot`). Describe symptoms (e.g. "chest pain and shortness of breath for two days, worse on stairs").
7. Answer DoctorBot's follow-up questions (severity, duration, associated symptoms). It assesses urgency (low/moderate/high), may emergency-halt on red flags, and recommends a **specialty** (e.g. Cardiology).
8. Tap **Book Appointment** from the recommendation (or Home → Book Appointment quick action).
9. Confirm/select **specialty** → browse doctors → tap a doctor for **profile** (bio, rating, fee, availability).
10. Pick a **date** then an open **time slot** → confirm. → "Appointment Booked", push notification, appointment now `pending`/`confirmed`.
11. Tap **Schedule** tab (2nd, `/schedule`) → see the booked appointment on the calendar; tap it for detail.

## CLIP 2 — PORTAL: doctor (sees the booking, completes the visit)
12. Open `provider.medime.dev` → login as **doctor** → lands on **Overview** (today's count, completed, pending, today's schedule).
13. Click **Appointments** tab → filter **Pending/Confirmed** → find the patient's appointment.
14. Confirm the appointment if pending (status action in row) → patient gets push + Socket.IO update.
15. When the patient arrives, open the appointment row → click **Complete Visit** (post-visit dispatcher modal).
16. Fill **Diagnosis / chief complaint** and **Clinical notes**.
17. Tick the **Next Action** boxes (they can be combined):
    - **Follow-up Consultation** → set **Follow-up date** (creates a follow-up reminder).
    - **Lab / X-Ray Referral** → click **+ Add Referral**, pick **lab** + **type** (lab/xray/mri/other) + **tests** (e.g. ECG, Lipid Panel). Add multiple referral rows if needed.
    - **Medication / Prescription** → use the medication builder (drug, dose, frequency, route, meal timing).
18. Click **Complete Visit** → appointment → `completed`; dispatcher writes `medical_histories`, creates referral(s) `pending`, creates follow-up reminder, fires FCM + Socket.IO to the patient.
19. (Optional standalone) **Prescriptions** tab → **+ New Prescription** → patient + diagnosis + meds (+ optional lab referral toggle) → **Create**.
20. **Lab Referrals** tab → see the referral you just created listed as `pending` with order #, patient, lab, tests.

## CLIP 3 — PORTAL: lab (fulfils the referral)
21. Login as **lab** → **Orders** tab (stats: Pending / Processing / Results Ready).
22. Click **Doctor Referrals** tab → the new referral shows under "Awaiting Upload".
23. Open the referral row → **Upload** → drag-drop or browse the **result file** (PDF/JPG/PNG) → add notes → **Upload Result**. → referral `uploaded`; patient gets FCM + `referral_result_ready`.
24. (Order-style results) **Orders** tab → advance an order through `pending → sample_collected → processing → results_ready`; use **Upload Test Results** modal to add structured rows (test, value, unit, ref range, flag) → **Upload Results**.
25. **Results** tab → confirm the issued result is listed and released.

## CLIP 4 — PORTAL: pharmacy (fills a refill) — needs CLIP 5 step from app first OR pre-seed
26. Login as **pharmacy** → **Orders** tab (Pending / Fulfilled stats) → incoming refill orders list.
27. Open a refill order → fulfil it (mark fulfilled). → patient gets push that the refill is ready.
28. **Inventory** tab → adjust stock / add drugs as needed.

## CLIP 5 — APP (mobile): Patient receives results, refills, history
29. Back in the app, tap the push **"Your lab results are ready"** → opens **Lab Results** (`/lab-results`). Tap the result to view the uploaded PDF/image; status `Uploaded`.
30. Tap **Meds** tab (4th, `/medications`) → open a medication → if low, tap **Refill** → confirm pharmacy + quantity → **Confirm Refill**. → status "Refill Requested", pharmacy receives it (this feeds CLIP 4).
31. Tap an appointment → **Appointment detail**: diagnosis, prescribed meds, lab referral card, follow-up.
32. Home → **View History** → **Medical History** timeline (`/medical-history`): visits, diagnoses, labs, prescriptions, referrals — chronological, each tappable.
33. Tap the **bell / Notifications** (`/notifications`): appointment confirmed, lab ready, refill ready, referral updates — each deep-links to the relevant screen.

## CLIP 6 — PORTAL: admin (oversight of the whole chain)
34. Open `admin.medime.dev` → login as **admin** → **Overview** (users, doctors, appointments, revenue + system status).
35. **Appointments** tab → find the appointment from the chain → edit date/time/type/status/notes if needed.
36. **Lab Orders** tab → filter by status → watch the order move through its lifecycle; change status if required.
37. **Audit Logs** tab → confirm every modification in the chain is logged (time, user, action, resource, IP).

---

# PER-PORTAL A-Z REFERENCE (every feature)

## PORTAL: admin (`admin.medime.dev`)
1. Login as admin (non-admin roles are rejected on this host).
2. **Overview** — total users, doctors, appointments, revenue, system status.
3. **Users** — toggle **Patients / Providers** pills; search; **+ Add Provider** (role doctor/hospital/pharmacy/lab → role-specific fields; temp password auto-emailed). Open any user → **detail panel**: activate/deactivate, **Stop 2FA**, **Send Reset** (temp password), **Delete (GDPR)** erasure, and for providers a **Team Members** add/list panel.
4. **Subscriptions** — view user/role/tier/price/status; change subscription tier/status (gates Pro features).
5. **License Verification** — **Pending / Verified** pills; approve or reject provider licenses.
6. **Appointments** — full list; open **Edit Appointment** (date, time, type, status, notes) → Save.
7. **Lab Orders** — status pills (All/Pending/Processing/Results Ready/Completed); change order status.
8. **Audit Logs** — security trail: time, user, action, resource, IP.
9. **Analytics** — revenue (8 wk), appointments by status, user growth by role; **Export CSV**.
10. **Waitlist** (super admin) — launch signups list; **Export CSV**.
11. **Access Control** (super admin) — permission matrix grid → toggles write to `admin_permissions`.
12. **Settings** — account name, change password, dark-mode toggle.

## PORTAL: doctor (`provider.medime.dev` → /doctor/dashboard)
1. Login as doctor → **Overview** (today / completed / pending + today's schedule).
2. **Appointments** — All/Pending/Confirmed/Completed tabs; confirm/cancel; **Complete Visit** (diagnosis, notes, next-action combo: follow-up date / lab+xray referrals via **+ Add Referral** / medication builder).
3. **My Patients** — directory; open **Patient Profile** modal; **AI Chat Summaries** modal; medical-history detail modal.
4. **Prescriptions** — **+ New Prescription** (patient, diagnosis, medication builder, optional lab-referral toggle with lab + tests) → Create.
5. **Lab Referrals** — referrals sent, with order #, patient, lab, tests, status.
6. **Staff** — **+ Add Staff** (name, email, role, permissions: inventory/orders/patients/reports/billing) ; edit / activate / remove.
7. **Availability** — weekly grid: per-day active toggle, start, end, slot length → **Save Schedule**.
8. **Profile** — first/last name, phone, specialization, experience, consultation price, bio → Save.
9. **CRM** (Pro) — opens the CRM workspace (see Pro CRM below).
10. **Note Templates** (Pro) — reusable SOAP templates: + New / edit / delete.
11. **Telemedicine** (Pro) — **+ New Session** (appointment id, URL, scheduled-at, duration).
12. **Waitlist** (Pro) — patient waitlist table with actions.
13. **Claims** (Pro) — **+ New Claim** (insurer, amount); update claim status.
14. **Revenue** (Pro) — date-range revenue chart (From/To → Apply).
15. **Billing** (Pro) — status filter; revenue summary; **+ New Invoice** (patient, due date, line items, tax → total) → Create.

## PORTAL: lab (`provider.medime.dev` → /lab/dashboard)
1. Login as lab → **Orders** (Pending/Processing/Results Ready stats; status tabs Pending/Sample Collected/Processing/Results Ready). Advance orders; **Upload Test Results** modal (date, notes, rows: test/value/unit/ref-range/flag).
2. **Results** — issued results list; view/manage released results.
3. **Doctor Referrals** — Awaiting Upload / Uploaded stats; **Refresh**; open referral → **Upload Result** (drag-drop PDF/JPG/PNG, notes) → Upload.
4. **Test Catalog** — available tests catalog.
5. **Staff** — add/edit/remove team members (same permission set).
6. **Profile** — lab name, phone, address, country/city, description → Save; **Available Services** checklist → Save Services.
7. **Report Templates** (Pro) — **+ New Template** (test name + custom fields).
8. **Equipment** (Pro) — equipment list; **Log Calibration** (result, pass/fail, notes).
9. **QC Records** (Pro) — **+ Add QC Record** (test, target, min, max, actual → pass/fail).
10. **Batches** (Pro) — **+ Create Batch** (batch code); **Add Sample** (sample code, referral id, collected-at).
11. **TAT Analytics** (Pro) — turnaround-time analytics.
12. **Billing** (Pro) — invoices (same invoice modal).

## PORTAL: pharmacy (`provider.medime.dev` → /pharmacy/dashboard)
1. Login as pharmacy → **Orders** (Pending/Fulfilled stats) → incoming refill orders; open → fulfil.
2. **Inventory** — drug inventory management (stock, add/edit).
3. **Sales CRM** — sales & revenue CRM view.
4. **Staff** — add/edit/remove team members.
5. **Profile** — pharmacy name, phone, email, address, country/city → Save.
6. **Suppliers** (Pro) — **+ Add Supplier** (name, email, phone); edit; status.
7. **Purchase Orders** (Pro) — **+ New PO** (supplier id, item rows: medication/qty/unit price) → Create.
8. **Batch Lots** (Pro) — **+ Add Lot** (medication, lot #, expiry, qty).
9. **Reorder Alerts** (Pro) — medication thresholds, last-alerted, active.
10. **Inv. Analytics** (Pro) — inventory analytics.
11. **Billing** (Pro) — invoices (same invoice modal).

## PORTAL: hospital (`provider.medime.dev` → /hospital/dashboard)
1. Login as hospital → **Overview** (total appointments, patients, departments).
2. **Appointments** — all hospital appointments (patient, doctor, specialty, date, status).
3. **Departments** — **+ Add Department**; manage list.
4. **Patients** — patient records (name, phone, last visit, type, status).
5. **Staff** — add/edit/remove team members.
6. **Profile** — hospital name, phone, email, address, country/city → Save.
7. **Beds** (Pro) — bed grid; **Admit Patient** (patient id, diagnosis, expected discharge).
8. **Shifts** (Pro) — **+ Add Shift** (staff id, dept, date, role, start/end).
9. **OR Rooms** (Pro) — **Book Operating Room** (doctor id, scheduled-at, duration, procedure).
10. **Equipment** (Pro) — equipment + **Log Maintenance** (result, pass/fail, notes).
11. **Financials** (Pro) — hospital financials.
12. **Billing** (Pro) — invoices (same invoice modal).

## PORTAL: staff (`provider.medime.dev` → /staff/dashboard)
1. Login as staff (account created by parent entity) → **Appointments** (Pending/Confirmed stats; assigned appointments).
2. **My Profile** — read-only (managed by entity).
3. **Tasks** — entity task list.
4. **Patients** — entity patients.
5. **Tasks board** (Pro) — Kanban Open/In Progress/Done; **+ New Task** (title, priority, due, assignee, description); drag between columns.
6. **My Shifts** (Pro) — personal schedule.
7. **Performance** (Pro) — performance metrics.
8. **Billing** (Pro) — invoices.

## PORTAL: Pro CRM (`/dashboard/crm.html`, shared by doctor/lab/pharmacy/hospital Pro)
1. Open **CRM** from any Pro provider sidebar.
2. **Pipeline** — Kanban of contacts by stage; drag cards between stages; add cards per column.
3. **Contacts** — searchable/filterable table; open a contact **drawer** (details, interactions log, tasks).
4. **Tasks** — grouped tasks (overdue/today/upcoming); check off; auto-generated tasks badge.
5. **Analytics** — metric cards, conversion funnel, date-range picker.

---

# APP (mobile) — A-Z REFERENCE (Flutter patient app)

Bottom nav (5 tabs): **Home `/` · Schedule `/schedule` · DoctorBot `/chatbot` · Meds `/medications` · Profile `/profile`.**

**Auth / onboarding**
- **Login** `/login`; **Register** multi-step `/register → identity → address → clinical → verify → complete`.
- **Forgot password** `/forgot-password` → **Reset password** `/reset-password`.
- **Email verification** `/verify-email`; **MFA verification** `/mfa-verify`; **Login approval waiting** `/login-approval` (approve a web login from the phone).
- **Lifestyle onboarding** `/lifestyle-onboarding`.

**Home tab** — greeting, active meds, upcoming appointments, recent history, quick actions (Book / Results / Lifestyle), Emergency SOS.

**Schedule tab** — calendar of appointments; tap → **Appointment detail** `/appointment/:id` (diagnosis, meds, referral, follow-up); reschedule `/reschedule/:id`; cancel.

**DoctorBot tab** — AI triage chat; urgency assessment; red-flag emergency halt; specialty recommendation; **Book** CTA; **Summary** `/summary` of the chat (shared with doctor).

**Booking flow** — `/booking` (specialty) → `/doctor/:id` (doctor profile) → `/book/slot` (date + time slot) → `/booking-result` (success/conflict/error) + push.

**Meds tab** — active prescriptions (drug, dosage, frequency, refills left, reminders); med detail; **Refill** `/medication-refill/:id` (pharmacy, qty → confirm); **Add medication** `/add-medication`.

**Lab Results** `/lab-results` — referral/result list (Pending/Uploaded); open uploaded PDF/image.

**Pharmacy order** `/pharmacy-order` — place/track pharmacy orders.

**Reports** `/reports` and **Report detail** `/report/:id`.

**Medical History** `/medical-history` — full chronological timeline (visits, labs, prescriptions, referrals); detail sheets.

**Notifications** `/notifications` — all alerts; deep-link to source screen.

**Family Care** `/family` and **Family member detail** `/family-member` — manage dependents.

**Profile tab** — overview; **Personal Info** `/personal-info`; **Insurance** `/profile/insurance`; **Emergency Contacts** `/profile/emergency-contacts`; **Security Settings** `/security-settings`; **MFA Setup** `/mfa-setup`; **Settings** `/settings` (notifications, theme, language EN/AR).

---

# RECORDING NOTES

- **Seed data first:** at least 1 active medication, 1 completed appointment with a lab referral, and a Pro subscription on the provider account so PRO tabs are unlocked.
- **Real-time:** keep two devices/windows side-by-side to capture Socket.IO hand-offs (doctor Complete Visit → patient push; lab upload → patient `referral_result_ready`).
- **Web clips:** record at 1080p; hold each screen 2-3s before clicking; use the same browser session so the 401-refresh doesn't interrupt.
- **Mobile capture (Android):**
  - List devices: `adb devices`
  - Record: `adb shell screenrecord /sdcard/medime_clipN.mp4` (Ctrl-C to stop, max 3 min/file — split long flows).
  - Pull: `adb pull /sdcard/medime_clipN.mp4 ./`
  - Use AVD `MediMe_Pixel`, package `com.medime.app`; run demo build with `--dart-define=SKIP_FCM=true` if you want to simulate notifications manually.
  - Enable Do-Not-Disturb except MediMe so only app notifications appear.
- **iOS:** use the simulator/device screen recording (iOS build needs macOS; not buildable on this machine).
