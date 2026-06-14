# MediMe — One Patient Journey (End to End)

A single linear flow: a new patient creates an account, triages with DoctorBot, books, attends, is prescribed and referred, receives lab results, gets medication, and requests a refill. Steps are numbered continuously. Each step is tagged with where it happens — **[APP]** (patient mobile app) or a provider web portal **[DOCTOR] / [LAB] / [PHARMACY]**. The app is the spine; provider steps appear only where they unblock the patient.

Tags: 📱 patient does it · 🩺 provider does it · 🔔 patient receives a push/real-time update.

---

## PHASE 1 — Create the account  📱 [APP]
1. Launch MediMe → **Login** screen → tap **Register**.
2. **Identity** — name, date of birth, gender, phone.
3. **Address** — country / city / street.
4. **Clinical** — allergies, chronic conditions, blood type.
5. **Verify email** — enter the 6-digit code sent to the email.
6. **Complete** — account created → land on **Home**.
7. (If shown) **Lifestyle onboarding** — quick lifestyle questions.
8. (Optional security) On next login: **MFA verification** (6-digit code) and/or **Login approval** if 2FA is enabled.

## PHASE 2 — Talk to DoctorBot  📱 [APP]
9. Home → tap the **DoctorBot** tab (chat icon) — note the medical disclaimer banner.
10. Describe symptoms in the input (or tap a quick-reply chip), e.g. *"chest pain and shortness of breath for two days, worse on stairs."*
11. Answer DoctorBot's follow-up questions one at a time (severity, duration, related symptoms) — the typing indicator shows between replies.
12. DoctorBot returns a **triage result**: suggested **specialty** (e.g. Cardiology), **urgency** level, and **possible considerations**, with a "not a diagnosis" note. *(If a red flag is detected it instead shows an emergency "Call now" button and stops.)*
13. Tap **Book Appointment** on the result — the triage notes + chat session carry into booking.

## PHASE 3 — Book the appointment  📱 [APP]
14. **Book Appointment** screen opens on the suggested specialty → browse the **doctor list**.
15. Tap a doctor → **doctor profile** (bio, rating, fee, availability).
16. **Select time slot** — pick a **date** on the 7-day strip → pick an open **time slot**.
17. **Notes** are pre-filled from DoctorBot (editable) → submit.
18. **Booking result: Success** — confirmation id, doctor, date, time. 🔔 booking-confirmed push arrives.
19. Tap **Schedule** tab → the appointment shows on the calendar (status pending/confirmed).

## PHASE 4 — Doctor confirms & the patient attends
20. 🩺 [DOCTOR] Doctor logs in (`provider.medime.dev`) → **Appointments** → finds the booking → **confirms** it. 🔔 patient gets a confirmation/reminder push.
21. 📱 [APP] On the day, the patient opens **Appointments → appointment detail** (doctor, date, time, type, fee) and attends the visit.

## PHASE 5 — Prescribed + referred (the visit)  🩺 [DOCTOR]
22. After seeing the patient, the doctor opens the appointment → **Complete Visit**.
23. Fills **Diagnosis** and **Clinical notes**.
24. Ticks the **Next Action** boxes (combinable):
    - **Medication / Prescription** → builds the prescription (drug, dose, frequency, route, timing).
    - **Lab / X-Ray Referral** → **+ Add Referral** → choose lab + type (lab/xray/mri) + tests (e.g. ECG, Lipid Panel).
    - **Follow-up** → sets a follow-up date (optional).
25. **Complete Visit** → appointment becomes **completed**; the system writes the medical-history record, creates the referral (status *pending*), and 🔔 pushes the patient (`appointment_completed`).
26. 📱 [APP] Patient sees the **"Visit complete"** snackbar/notification → appointment detail now shows the diagnosis, notes, prescription, and the pending lab referral.

## PHASE 6 — Referral fulfilled → results received
27. 🩺 [LAB] Lab logs in → **Doctor Referrals** → the new referral is "Awaiting Upload".
28. Lab opens it → **Upload Result** → drops the result file (PDF/JPG/PNG) + notes → **Upload**. Referral → *uploaded*; 🔔 fires `referral_result_ready` to the patient.
29. 📱 [APP] Patient taps the **"Your lab results are ready"** push → **Lab Results** → opens the result → **View Full Report** (the uploaded PDF/image). The green hint offers to have DoctorBot explain the results.

## PHASE 7 — Medication: add, then receive  📱 [APP]
30. Tap the **Meds** tab → the prescribed medication appears under **Active Prescriptions** (name, dosage, frequency, doses remaining).
31. Open a medication → tap the **check circle** to mark a dose **taken** (and use the home **medication reminder** card going forward).

## PHASE 8 — Request a refill → pharmacy fills it
32. 📱 [APP] When a med runs low (doses < 5), the **low-stock warning** appears → tap **Refill**.
33. On **Request Refill**: confirm the medication, **select pharmacy** (loaded live from the backend pharmacy directory), add optional notes → **Submit Refill Request**. The order is created via `POST /refills/order` (server prices it from `medications.price`) and routes to the chosen pharmacy.
34. 🩺 [PHARMACY] Pharmacy logs in → **Orders** → the incoming refill order appears → **fulfil** it. 🔔 patient gets a "refill ready" push (`refill_update`).
35. 📱 [APP] Patient sees the refill-ready notification → collects/receives the medication; the med's doses-remaining updates.

## PHASE 9 — The record, looking back  📱 [APP]
36. **Medical History** (Home → Medical History) → three tabs: **Prescriptions**, **Lab Results**, **Pending Referrals** — the whole journey is now on the timeline; tap any entry for its detail sheet.
37. **Notifications** → the full chain in one place (booked → confirmed → visit complete → lab ready → refill ready), each deep-linking to its screen.

---

# Cheat-sheet (clip order for recording)

| # | Clip | Where | What |
|---|------|-------|------|
| 1 | Create account | 📱 App | Register → identity → address → clinical → verify → home |
| 2 | DoctorBot triage | 📱 App | Symptoms → Q&A → specialty + urgency → Book |
| 3 | Book appointment | 📱 App | Specialty → doctor → date → slot → success |
| 4 | Confirm + attend | 🩺 Doctor / 📱 App | Doctor confirms; patient opens detail |
| 5 | Complete visit | 🩺 Doctor | Diagnosis + prescription + lab/xray referral |
| 6 | Lab uploads result | 🩺 Lab | Doctor Referrals → Upload Result |
| 7 | View results | 📱 App | Push → Lab Results → View Full Report |
| 8 | Medications | 📱 App | Active prescription → mark taken |
| 9 | Refill | 📱 App | Low stock → select pharmacy → submit |
| 10 | Pharmacy fulfils | 🩺 Pharmacy | Orders → fulfil → push |
| 11 | History + notifications | 📱 App | Timeline + notification chain |

---

# Recording notes
- **Two screens side by side** (phone + provider browser) so the real-time hand-offs land on camera: doctor Complete Visit → app push; lab Upload → app `referral_result_ready`; pharmacy fulfil → app `refill_update`.
- **Seed/setup:** a Pro subscription on the provider accounts (so no upgrade banners); a clean patient email for registration.
- **Android capture:** `adb devices` → `adb shell screenrecord /sdcard/clipN.mp4` (Ctrl-C to stop, 3-min max — split clips) → `adb pull /sdcard/clipN.mp4 ./`. AVD `MediMe_Pixel`, package `com.medime.app`, demo flag `--dart-define=SKIP_FCM=true` to trigger notifications manually. Do-Not-Disturb on, MediMe excepted.
- **Pacing:** hold each screen 2–3s before tapping; type DoctorBot messages slowly so the typing indicator reads on camera.

> Note: the refill flow is fully wired — the screen loads pharmacies from `GET /pharmacy/directory` and submits via `POST /refills/order`, so the order appears in the Pharmacy portal Orders tab in real time. For non-zero order totals, ensure the medication has a `price` set (patients can set it on the Add-Medication screen; doctors can set it when prescribing).
