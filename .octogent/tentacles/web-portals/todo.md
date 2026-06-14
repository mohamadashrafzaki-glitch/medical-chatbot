# Web Portals — Open Items

- [x] [FEAT-JOIN-GATE-WEB-001] Doctor portal patient profile access.
  doctor.html: add #patient-profile-modal (name, DOB, blood type, allergies, conditions, last-10 history events).
  doctor-dashboard.js: confirmed apt row — "View Profile" btn enabled if patient_joined_at||!require_join_now, else disabled+gray tooltip; on click GET /api/appointments/:id/patient-profile → populate + show modal.
  Deploy website. DEPENDS_ON: backend-api FEAT-JOIN-GATE-API-001 deployed.

- [x] [BUG-ADMIN-LOAD-001] Admin portal overview data never auto-loaded — added `switchTab('overview');` at end of `website/js/admin-dashboard.js` (module deferred = DOM ready at exec time). Committed bba26043, SCPd to /opt/medime/website/js/.

- [x] [BUG-ADMIN-001] 2FA badge visibility — `website/js/admin-dashboard.js` loadUsers() lines 81-83: change `mfaBadge` to return `''` when off (currently emits gray 'slate 2FA Off' for every user, drowning out green 'teal 2FA On'). Fix: `const mfaBadge = on => on ? '<span class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-teal-50 text-teal-700">2FA On</span>' : '';`. Deploy website via SCP.

- [x] [FEAT-ADMIN-GDPR] Admin portal — GDPR account deletion: add "Delete (GDPR)" button per non-admin user row in Users tab; confirmation modal shows user email + irreversible warning; calls DELETE /api/admin/users/:id via apiClient.request(); on 200 shows toast + removes row; button hidden for role==='admin' rows; deploy website.

- [x] Add Socket.IO client to pharmacy dashboard: wire `refill_update` event for real-time order status updates (currently poll-based; client infra needed before web dashboards can consume the event bus)

- [x] [PRO-SaaS] Add Pro tab sections + upgrade banner to 5 provider dashboards. Edit `website/` only (rsync deploys to all portal targets).
  - **Upgrade banner (all 5 dashboards):** Inject a locked-state banner element visible only when `subscription_tier !== 'premium'` (read from `/api/auth/me` or existing dashboard session data). Banner text: "Unlock Pro — contact sales@medime.dev". Style: `--surface-raised` background, `--primary` border-left 3px, dismiss-on-upgrade.
  - **`website/dashboard/doctor.html` + `website/js/pro-doctor.js`:** Add Pro nav tabs: "Note Templates" (list/create/edit/delete reusable SOAP templates with title + content fields), "Telemedicine" (session list with meeting URL, status badge, duration — create/edit modal), "Waitlist" (patient waitlist table per date slot, dequeue action), "Insurance Claims" (claim table: insurer/amount/status, create modal, status dropdown: submitted/approved/rejected/paid), "Revenue" (bar chart by month, breakdown table by service type, date range picker). All data via `apiClient.request()` hitting `/api/pro-doctor/*` endpoints.
  - **`website/dashboard/hospital.html` + `website/js/pro-hospital.js`:** Add Pro nav tabs: "Beds" (ward-grouped bed grid with status colour badges: available=green, occupied=amber, maintenance=red; admit/discharge action modals), "Shifts" (weekly calendar grid per staff member, create/edit shift modal with conflict error display), "Operating Rooms" (OR list + booking timeline per OR, book/cancel modal), "Equipment" (equipment table with next-maintenance date highlight if overdue, maintenance log drawer), "Financials" (revenue chart by department, monthly trend). All via `/api/pro-hospital/*`.
  - **`website/dashboard/pharmacy.html` + `website/js/pro-pharmacy.js`:** Add Pro nav tabs: "Suppliers" (supplier table: name/contact/status, CRUD modal with encrypted fields sent as plaintext — backend encrypts), "Purchase Orders" (PO list: reference/supplier/status/total, create PO modal with line-item builder, "Mark Received" action), "Batch Lots" (batch table per inventory item: lot/expiry/qty, create modal), "Reorder Alerts" (alert configuration table: medication/threshold/active toggle), "Inventory Analytics" (cards: turnover rate, dead stock count, fast movers top-5, margin summary). All via `/api/pro-pharmacy/*`. Note: core inventory tab (existing FREE tab) untouched.
  - **`website/dashboard/lab.html` + `website/js/pro-lab.js`:** Add Pro nav tabs: "Report Templates" (template list: test name/fields schema preview, CRUD modal with dynamic field builder for `fields_schema` JSONB), "Equipment & Calibration" (equipment table with calibration status badge, log calibration modal, next-calibration countdown), "QC Records" (QC table: test/control/pass-fail badge, add record modal with min/max/actual inputs), "Batches" (batch list: code/status/sample count, create batch modal, assign-referral action), "TAT Analytics" (avg turnaround hours per test type bar chart). All via `/api/pro-lab/*`.
  - **`website/dashboard/staff.html` + `website/js/pro-staff.js`:** Add Pro nav tabs: "Tasks" (task board: open/in-progress/done columns with drag-or-button status update, create task modal: title/assigned_to/due_date/priority), "My Shifts" (read-only weekly schedule grid from `/api/pro-staff/my-shifts`), "Performance" (completion rate donut, tasks-by-status bar). All via `/api/pro-staff/*`.
  - **`website/js/billing.js` + billing modal injected into all 5 Pro dashboards:** "Billing" nav item (hidden for basic tier). Invoice list: number/patient/total/status/due date. "New Invoice" modal with dynamic line-item rows (description/qty/unit price → auto-subtotal), tax rate input, total preview. "Mark Paid" action. Revenue summary card (MTD + YTD). All via `/api/billing/*`.
  - **Conventions:** All arithmetic wrapped `(parseFloat(x)||0).toFixed(2)`. All SVGs in `.icon-box`. All response arrays normalized `const list = data.items || data || []`. Text tokens ≥7:1 AAA. No raw `fetch()` — all via `apiClient.request()`. Numeric displays use `font-variant-numeric: tabular-nums` class.
  - **DEPENDS_ON: backend-api Pro routes live at /api/pro-doctor, /api/pro-hospital, /api/pro-pharmacy, /api/pro-lab, /api/pro-staff, /api/billing**

- [x] [FEAT-ADMIN-USER-MGMT] Admin users tab split + user detail modal — `website/js/admin-dashboard.js` + `website/dashboard/admin.html` ONLY:
  (1) `admin.html`: add `#user-detail-modal` overlay shell — full-screen semi-transparent backdrop, centered card with: header row (last 4 of UUID + email + role badge + close ×), status section (Active/Inactive badge, 2FA enabled/disabled badge), action button row (Deactivate/Activate, Stop 2FA [hidden when mfa_enabled===false], Delete GDPR, Send Reset), send-reset sub-panel (hidden by default: email input + "Send" button + cancel link).
  (2) `admin-dashboard.js` — Users tab changes:
    - Replace single role dropdown filter with two pill sub-tabs: "Patients" + "Providers"
    - `loadUsers(type)`: Patients calls `GET /admin/users?role=patient`; Providers calls `GET /admin/users?role=provider`; both paginated, search preserved
    - Table columns: Patients = Name / Email / Status / 2FA / Created / (click row); Providers = Name / Email / Role / Status / 2FA / Created / (click row)
    - `mfa_enabled` badge: green "2FA On" or slate "2FA Off"
    - Clicking any `<tr>` (except action buttons) calls `openUserModal(userId)`
    - `openUserModal(id)`: fetch `GET /admin/entity-profile/:id`; populate modal fields; show modal
    - "Stop 2FA" button: calls `PUT /admin/users/:id/disable-mfa`; on 200 refresh modal + toast "2FA disabled"
    - "Send Reset" button: reveals send-reset sub-panel; submit calls `POST /admin/users/:id/send-password-reset` with `{targetEmail}`; on 200 hide panel + toast "Reset email sent to <email>"
    - "Deactivate/Activate" in modal: calls existing `toggleUser(id)` then refreshes modal
    - "Delete GDPR" in modal: calls existing `confirmGdprDelete(id, email)` then closes modal
    - deploy website
  - **DEPENDS_ON: backend-api FEAT-ADMIN-USER-MGMT endpoints deployed**

- [x] [APPT-AVAIL-002] Add "Availability" tab to `website/dashboard/doctor.html` + `website/js/doctor-dashboard.js`: 7-day weekly grid, each row has start_time/end_time inputs + slot_duration dropdown (15/20/30/45/60 min) + Save (POST if new, PUT if existing) + Delete + active toggle. Fetches GET /api/doctors/availability on load. Deploy website. DEPENDS_ON: APPT-AVAIL-001

- [x] [BUG-REF-LAB-001b] DONE. doctor.html: #cv-lab-dest select in cv-lab-section. doctor-dashboard.js: ensureLabDirectory()+labOptionsHtml() shared helpers (also htmlEscape-hardened #rx-lab), populateCvLabDest() on modal open (cached), submitCompleteVisit() requires labId when nextAction==='lab' (toast abort) and sends payload.labId. node --check clean. DEPENDS_ON: backend-api BUG-REF-LAB-001a ✓.

- [x] [FEAT-ID-LAST4-WEB-001] admin-dashboard.js openUserModal(): after populating modal from GET /api/admin/entity-profile/:id, inject an ID row showing idType label + ****XXXX masked last4 value; hide entirely when national_id_last4 is null; htmlEscape all values. Deploy website. DEPENDS_ON: backend-api FEAT-ID-LAST4-API-001 deployed.

- [x] [BUG-LAB-UPLOAD-001] Fix 3 lab result bugs in `website/js/lab-dashboard.js`:
  1. `submitReferralUpload` (~line 491): rename `results_payload_url` → `resultsPayloadUrl` in the `api.put` body payload (field name mismatch causes Joi 400)
  2. `submitResults` (~line 308): replace silent `.filter(i => i.testName && i.value)` with pre-submit check — collect rows where testName filled but value empty, toast "Fill value for: <names>" and return early
  3. `addResultRow` (~line 278): replace unit `<input>` with `<select>` of standard lab units: `g/L`, `mg/dL`, `mmol/L`, `μmol/L`, `IU/L`, `U/L`, `mEq/L`, `%`, `x10³/μL`, `x10⁶/μL`, `sec`, `pg`, `fL`, `ng/mL`, `mIU/mL`, `other`
  DEPENDS_ON: backend-api BUG-LAB-UPLOAD-001 (Joi schema fix) — parallel OK

- [x] [BUG-DATE-TZ-001] Fix UTC date parse bug in formatDate — affects all web portals.
  `website/js/api.js` lines 188-191 + `website/js/crm.js` line 289: replace `new Date(d)` with
  `const [y,m,day]=d.split('T')[0].split('-').map(Number); new Date(y,m-1,day)`. Deploy both files.

- [x] [BUG-DOCTOR-PROFILE-001] Enhance openPatientProfileModal in doctor-dashboard.js.
  Destructure data.medications, data.prescriptions, data.pastAppointments from API response.
  After existing profile rows block, render 4 sections:
  (1) Current Medications — rows of name/dosage/frequency/prescribingDoctor, empty-state "None on record"
  (2) Prescription History — per-prescription: doctor+date header, diagnosis line, nested medication item list
  (3) Past Appointments — rows of date/doctor/type, empty-state "No completed appointments"
  (4) Medical History (existing histHtml, keep as-is)
  Also fix silent-empty: if all row() calls return '' wrap with fallback <p>No profile information on record</p>
  Deploy website. DEPENDS_ON: backend-api BUG-DOCTOR-PROFILE-001 deployed.

- [x] [FEAT-SUMM-VIEW-003] Doctor portal — view patient chat summaries. `website/dashboard/doctor.html` (+ `website/js/doctor-dashboard.js` if present, else inline). In appointment row / patient detail, add "Chat Summaries" action that fetches `GET /api/chat/summaries/patient/:patientId` via `apiClient.request()` and renders a modal: per-summary card (title, symptoms, recommendations, alert_message highlighted). Empty-state "No summaries". Arithmetic-safe, AAA contrast, no raw fetch. Deploy website. DEPENDS_ON: backend-api FEAT-SUMM-VIEW-002 deployed.
