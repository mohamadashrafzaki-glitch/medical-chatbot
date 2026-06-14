# MediMe Patient Journey — Recording Manifest

**Date:** 2026-06-14
**Backend:** live `medime.dev` (no local test stack available; authorized by user)
**Emulator:** AVD `Pixel_4`, package `com.medime.app`, release APK `releases/MediMe.apk`
**Patient (journey):** `mo.ussa03mohamed@gmail.com` (id `c8f7288e-…`) — registered + email‑verified for this run
**Provider accounts:** doctor `dr.adam.smith@medime-test.com` (Cardiology), lab `quicktest.lab@medime-test.com`, pharmacy `medcare.pharmacy@medime-test.com`
**Appointment:** `d1d6d723-…e9ea3` · conf `MED-A167BEA9` · Mon 15 Jun 12:30 · $120
**Referrals:** lab `7cc297f8-…` (ECG, Lipid Panel) → uploaded · xray `c8042314-…` (Chest X‑Ray) → pending
**Prescription:** `ef5d4e4f-…` Aspirin 81mg + Atorvastatin 20mg · **Refill order:** `27aa9d2c-…` (ORD-MQDVON7P)

> `.mp4` clips are git‑ignored; only this manifest is committed.
> Provider steps were executed via the documented **API** (no browser recorder available); the patient **app** side of each hand‑off was recorded.

---

## Clip → doc step map (pass/fail)

| # | Clip file | Phase / steps | Result | Notes |
|---|-----------|---------------|--------|-------|
| 01 | `01_create_account_a.mp4` `…_b.mp4` `…_c_servererror.mp4` `…_d_login_home.mp4` | Phase 1, steps 1–6 | ⚠️ PARTIAL | Full 4‑step register wizard recorded (identity, address, clinical). **Complete Registration → HTTP 500** (BUG‑1). Account was created server‑side but left unverifiable; journey patient provisioned via API + verified, then app **login → Home** recorded (clip d). |
| 02 | `02_doctorbot_a.mp4` `…_b.mp4` | Phase 2, steps 9–13 | ✅ PASS (1 clinical bug) | Disclaimer + multi‑turn symptom intake + triage card (specialty/urgency/considerations + **Book Appointment**). Triage routed chest‑pain to **Neurology** not Cardiology, no red‑flag (BUG‑3). Mid‑session 401s surfaced as "Access token required" chat bubbles (BUG‑2). |
| 03 | `03_book_a.mp4` `…_b.mp4` | Phase 3, steps 14–19 | ✅ PASS | Specialty filter → doctor list → Dr. Adam Smith → date strip (Mon 15) → slot (12:30) → **Appointment Confirmed** (conf id, doctor, date, fee). Booked via Home→Book tile (triage‑card Book button was unresponsive). |
| 04 | `04_confirm_attend.mp4` | Phase 4, steps 20–21 | ✅ PASS | Appointment already `confirmed` (booking auto‑confirms via double‑booking guard, so the explicit doctor‑confirm step is a no‑op). App **Appointment Details** shows doctor/date/time/type/fee. Minor: date renders as raw ISO `2026-06-15T00:00:00.000Z`. |
| 05 | `05_complete_visit.mp4` | Phase 5, steps 22–26 | ✅ PASS (provider via API) | Doctor `complete-visit` (diagnosis "Stable angina; exertional chest pain w/ HTN", lab+xray referrals) + prescription — both via API (200/201). App reflects: **Medication Reminder (Aspirin)** on Home, visit moved off Upcoming. Full diagnosis/referral/Rx timeline shown in clip 11. |
| 06 | *(no app clip — provider/API)* | Phase 6, steps 27–28 | ✅ PASS (provider via API) | Lab `PUT …/referrals/7cc297f8/upload` → referral `uploaded`, `referral_result_ready` + FCM fired. Result file = placeholder PDF (file‑service upload not exercised). |
| 07 | `07_view_results_a.mp4` `…_b.mp4` | Phase 6, step 29 | ✅ PASS | Real‑time "Lab results available" banner landed; **Medical History → Lab Results** shows ECG/Lipid notes; detail sheet → **Open Document** opens the report PDF (placeholder content). |
| 08 | `08_meds.mp4` | Phase 7, steps 30–31 | ✅ PASS | **My Medications**: Active Prescriptions (Aspirin, Atorvastatin) + "Refill Needed Soon". Marked Aspirin dose **taken** (check‑circle → green ✓; reminder rotated to Atorvastatin). doses‑remaining shows 0 (med tracker seeds at stock 0 = "prescribed, not yet filled"). |
| 09 | `09_refill.mp4` | Phase 8, steps 32–33 | ✅ PASS (app local‑only) | **Request Refill**: med, hardcoded pharmacy list (MediMe Partner/CureRx/MedPlus), notes, **Submit → local "Refill request submitted!" snackbar** (no API call — matches appendix). The pharmacy‑visible order was created via API instead. |
| 10 | *(no app clip — provider/API)* | Phase 8, steps 34–35 | ⚠️ PASS w/ bug | Patient refill order created via API (ORD‑MQDVON7P). Pharmacy fulfil **`status:"ready"` → HTTP 500** (BUG‑4 enum desync); fulfilled with `delivered` (valid) → `refill_update` fired. Reflected in clip 11 notifications ("Order …: delivered"). |
| 11 | `11_notifications.mp4` `11_medical_history.mp4` | Phase 9, steps 36–37 | ✅ PASS | **Notifications**: full chain — Appointment Confirmed → Referrals Issued → New Prescription → Test Results Ready → Order Placed → Order delivered. **Medical History** 3 tabs: Prescriptions (Stable angina), Lab Results (ECG/Lipid), Pending Referrals (Chest X‑Ray awaiting). |

Legend: ✅ matches doc · ⚠️ deviates (bug filed/noted).

---

## Bugs found (reported to octogent terminal‑3 while it was running; #4 logged here after terminal‑3 stopped)

| # | Severity | Phase | Summary | Suspected layer |
|---|----------|-------|---------|-----------------|
| 1 | HIGH | 1·6 | Patient register returns **500**; `users` row created but route fails before verification‑code step → orphan, unverifiable account (retry 409). Identical field values succeed via API → app serializes a field (gender casing / DOB format) the DB rejects; route also lacks a transaction. | app payload + backend `auth.routes.js:156-214` |
| 2 | HIGH | 2·4·9 | App effectively **signs out every ~15 min** (access‑JWT TTL). Two facets: (a) Dio 401 interceptor **never silently refreshes**, so DoctorBot/Appointments/Notifications show raw **"Access token required"** and "Try again" doesn't recover; (b) **no session restore on restart** — cold start lands on Login instead of rehydrating from secure storage. Required ~6 manual re‑logins during the run. | app `core/network` Dio refresh interceptor + boot session restore |
| 3 | HIGH | 2 | DoctorBot **mis‑triages** chest pain + dyspnea + diaphoresis + HTN → **Neurology** (considerations: tension headache/pharyngitis/influenza); **no emergency red‑flag** despite cardiac presentation. | `triage-engine/` symptom→specialty fusion + red‑flag rules |
| 4 | HIGH | 8 | Pharmacy order status **`ready`/`confirmed` → 500**: app `ALLOWED_ORDER_STATUSES` (pharmacy.routes.js:249) lists `confirmed,ready` but DB enum `order_status` (schema.sql:13) = `pending,processing,shipped,delivered,cancelled`. App‑guard passes then Postgres enum rejects. | enum/const desync (DB + backend; likely web pharmacy portal too) |
| 5 | HIGH | 8 | **Refill screen is hardcoded** — local "submitted" snackbar, static pharmacy list (MediMe Partner/CureRx/MedPlus), **no API call**, so a patient refill never reaches a real pharmacy. Order had to be created out‑of‑band via API to make Phase 8/10 work. | app refill page + repo (no Dio call); wire to `/api/pharmacy/directory` + `/api/pharmacy/patient-order` |

**Minor (not filed):** appointment‑detail date shows raw ISO timestamp; a visit completed before its scheduled (future) date appears in neither Upcoming nor Past appointments tab.

**Channel note:** BUG‑1/2/3 + the BUG‑2 escalation were first delivered to `terminal-3` (msg‑1…4) while it ran. `terminal-3` later stopped. All four bugs were re‑dispatched to the live **`terminal-2`** fix channel (BUG‑1 msg‑5, BUG‑2 msg‑6, BUG‑3 msg‑7, BUG‑4 msg‑8), plus the two minor nits (msg‑9) and **BUG‑5 hardcoded refill (msg‑10)**. BUG‑4 and BUG‑5 were only ever delivered to `terminal-2`.

## Deviations from happy path (environment/automation, not product bugs)
- No local test backend (no docker/Postgres/.env) → recorded against **live `medime.dev`** (user‑authorized).
- Emulator DNS resolver glitched mid‑run → cold‑rebooted emulator with `-dns-server 8.8.8.8` to restore connectivity.
- Triage‑card **Book Appointment** button did not respond to taps → booked via the Home **Book Appointment** tile (same flow).
