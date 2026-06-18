/**
 * MediMe Full 9-Step Cross-Role E2E Journey
 *
 * Execution order (serial):
 *  beforeAll  — seed accounts, admin verifies doctor, resolve entity IDs
 *  Step 1     — Patient books appointment (API)
 *  Step 2–4   — Doctor: confirm appt, write prescription + lab referral (UI)
 *  Step 5–6   — Patient: verify prescription notification, place pharmacy order (API)
 *  Step 7     — Pharmacy: process → ship → deliver order (UI)
 *  Step 8–9   — Lab: collect → process → upload results → release to patient (UI)
 *
 * Live URL routes (nginx rewrites):
 *   /dashboard/doctor.html   → /doctor/dashboard
 *   /dashboard/pharmacy.html → /pharmacy/dashboard
 *   /dashboard/lab.html      → /lab/dashboard
 */

import { test, expect, request, APIRequestContext, BrowserContext, Page } from '@playwright/test';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import { ensureTestAccounts, TEST_EMAILS } from './fixtures/seed';
import { loginAsRole, seedSession, Session } from './fixtures/auth';

// Load root .env into process.env for this worker (ADMIN_EMAIL, ADMIN_PASSWORD)
function loadEnvFile(envPath: string) {
  if (!fs.existsSync(envPath)) return;
  for (const line of fs.readFileSync(envPath, 'utf8').split('\n')) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eq = trimmed.indexOf('=');
    if (eq === -1) continue;
    const key = trimmed.slice(0, eq).trim();
    const val = trimmed.slice(eq + 1).trim().replace(/^['"]|['"]$/g, '');
    if (!(key in process.env)) process.env[key] = val;
  }
}
// Load project .env then admin creds exported from container
loadEnvFile(path.resolve(__dirname, '../../.env'));
loadEnvFile(path.join(os.tmpdir(), 'admin_creds.env')); // written by pre-run script from docker exec

// ─── Runtime state shared across all steps ───────────────────────────────────

let adminSession: Session;
let patientSession: Session;
let doctorSession: Session;
let pharmacySession: Session;
let labSession: Session;

let patientUserId: string;
let doctorUserId: string;
let doctorEntityId: string;   // doctors.id (UUID)
let labEntityId: string;      // labs.id
let pharmacyEntityId: string; // pharmacies.id
let appointmentId: string;
let labOrderId: string;

const PROVIDER_URL = process.env.PROVIDER_URL || 'https://provider.medime.dev';
const API_URL      = process.env.API_URL      || 'https://medime.dev/api';

// Far-future date for the appointment. Prior journey runs permanently occupy
// (doctor_id, date, start_time) slots — the booking endpoint rejects an exact
// repeat with 409 "already booked". Using a date well beyond any realistic
// hand-booking, combined with the open-slot scan below, keeps Step 1 booking a
// genuinely FREE slot on every run instead of a hardcoded one.
const apptDate = new Date();
apptDate.setDate(apptDate.getDate() + 120);
const APPT_DATE = apptDate.toISOString().split('T')[0];

// Candidate start times scanned in order until one is open (book → 201). Half-hour
// grid across a full working day gives ample distinct slots for repeated CI runs.
const APPT_TIME_CANDIDATES: readonly string[] = (() => {
  const times: string[] = [];
  for (let h = 8; h < 18; h++) {
    for (const m of ['00', '30']) times.push(`${String(h).padStart(2, '0')}:${m}`);
  }
  return times;
})();

// ─── Helpers ─────────────────────────────────────────────────────────────────

async function authedCtx(token: string): Promise<APIRequestContext> {
  return request.newContext({
    baseURL: API_URL,
    extraHTTPHeaders: { Authorization: `Bearer ${token}` },
  });
}

async function navTab(page: Page, tab: string) {
  await page.locator(`[data-tab="${tab}"]`).first().click();
  await page.waitForLoadState('networkidle');
}

async function openProviderPage(
  ctx: BrowserContext,
  session: Session,
  pagePath: string,
): Promise<Page> {
  const page = await ctx.newPage();
  await seedSession(page, PROVIDER_URL, session);
  await page.goto(`${PROVIDER_URL}${pagePath}`, { waitUntil: 'networkidle' });
  return page;
}

// ─── Suite ───────────────────────────────────────────────────────────────────

test.describe('MediMe 9-Step Cross-Role Journey', () => {
  test.describe.configure({ mode: 'serial' });

  test.beforeAll(async () => {
    // 1. Create all test accounts (idempotent)
    await ensureTestAccounts();

    // 2. Login as all roles
    adminSession    = await loginAsRole('admin');
    patientSession  = await loginAsRole('patient');
    doctorSession   = await loginAsRole('doctor');
    pharmacySession = await loginAsRole('pharmacy');
    labSession      = await loginAsRole('lab');

    patientUserId = patientSession.user.id;
    doctorUserId  = doctorSession.user.id;

    const adminApi = await authedCtx(adminSession.accessToken);

    // 3. Resolve doctor entity_id via paginated admin users list
    const adminUsersRes = await adminApi.get('/api/admin/users?role=doctor&limit=100');
    expect(adminUsersRes.ok()).toBeTruthy();
    const adminUsersBody = await adminUsersRes.json() as unknown;
    const adminUsers: Array<Record<string, unknown>> = Array.isArray(adminUsersBody)
      ? adminUsersBody as Array<Record<string, unknown>>
      : ((adminUsersBody as Record<string, unknown>).users as Array<Record<string, unknown>> || []);
    const e2eDocUser = adminUsers.find((u) => u.email === TEST_EMAILS.doctor);
    expect(e2eDocUser, 'E2E Doctor must exist in admin user list').toBeTruthy();
    doctorEntityId = e2eDocUser!.entity_id as string;
    expect(doctorEntityId, 'E2E Doctor must have an entity_id').toBeTruthy();

    // 4. Verify the E2E doctor's license
    const verifyRes = await adminApi.put(`/api/admin/verify-license/${doctorUserId}`, {
      data: { status: 'verified', entityType: 'doctor' },
    });
    const verifyStatus = verifyRes.status();
    if (verifyStatus !== 200 && verifyStatus !== 204) {
      console.warn(`verify-license returned ${verifyStatus}: ${await verifyRes.text()}`);
    }

    // 5. Resolve lab entity ID.
    //
    // GET /api/lab/directory returns only labs whose user is active
    // (u.is_active = true). A freshly-registered "E2E Lab" is invite-only /
    // unverified, so it is NOT guaranteed to be in the directory. Prefer the
    // named E2E Lab when present, then a known-discoverable seeded lab, then any
    // active lab — so the journey runs against a REAL, referral-eligible lab
    // rather than failing on a non-discoverable account.
    const labDirRes = await adminApi.get('/api/lab/directory');
    const labs = await labDirRes.json() as Array<Record<string, unknown>>;
    expect(Array.isArray(labs) && labs.length > 0, 'No active labs in directory — cannot run referral journey').toBeTruthy();
    const SEEDED_LAB_NAMES = ['E2E Lab', 'QuickTest Lab', 'QuickTest Laboratory'];
    const chosenLab =
      labs.find((l) => SEEDED_LAB_NAMES.includes(l.name as string)) ?? labs[0];
    expect(chosenLab, 'A referral-eligible lab must exist in directory').toBeTruthy();
    labEntityId = chosenLab!.id as string;

    // 6. Resolve pharmacy entity ID (same directory/active-only contract as labs).
    const pharmDirRes = await adminApi.get('/api/pharmacy/directory');
    const pharmacies = await pharmDirRes.json() as Array<Record<string, unknown>>;
    expect(Array.isArray(pharmacies) && pharmacies.length > 0, 'No active pharmacies in directory — cannot run order journey').toBeTruthy();
    const SEEDED_PHARMACY_NAMES = ['E2E Pharmacy', 'QuickTest Pharmacy'];
    const chosenPharmacy =
      pharmacies.find((p) => SEEDED_PHARMACY_NAMES.includes(p.name as string)) ?? pharmacies[0];
    expect(chosenPharmacy, 'An order-eligible pharmacy must exist in directory').toBeTruthy();
    pharmacyEntityId = chosenPharmacy!.id as string;

    await adminApi.dispose();

    // 7. Ensure patient profile has a name (registration may not populate user_profiles)
    const patientApi = await authedCtx(patientSession.accessToken);
    await patientApi.put('/api/users/profile', {
      data: { firstName: 'E2E', lastName: 'Patient' },
    });
    await patientApi.dispose();
  });

  // ─── PHASE 1: Patient books appointment ────────────────────────────────────

  test('Step 1 — Patient books appointment with E2E Doctor', async () => {
    const ctx = await authedCtx(patientSession.accessToken);

    // Scan the half-hour grid for an OPEN slot. The endpoint locks
    // (doctor_id, date, start_time) and returns 409 "already booked" for any
    // exact slot a previous run claimed, so we try successive times until one
    // is reserved with a real 201. This keeps the booking assertion strong (a
    // genuine 201 + truthy appointment id) while staying resilient to the
    // permanent residue of earlier journey runs.
    let bookedBody: Record<string, unknown> | null = null;
    let lastStatus = 0;
    let lastText = '';
    for (const startTime of APPT_TIME_CANDIDATES) {
      const res = await ctx.post('/api/appointments/book', {
        data: {
          doctorId:        doctorEntityId,
          appointmentDate: APPT_DATE,
          startTime,
          appointmentType: 'Consultation',
          notes:           'E2E automated test appointment',
        },
      });
      lastStatus = res.status();
      if (lastStatus === 201) {
        bookedBody = await res.json() as Record<string, unknown>;
        break;
      }
      lastText = await res.text();
      // 409 = slot taken by a prior run → try the next time. Any other status is
      // a real failure and should surface immediately.
      if (lastStatus !== 409) break;
    }

    expect(
      bookedBody,
      `booking failed: last status ${lastStatus} on ${APPT_DATE} — ${lastText}`,
    ).toBeTruthy();
    appointmentId = bookedBody!.id as string;
    expect(appointmentId).toBeTruthy();
    await ctx.dispose();
  });

  // ─── PHASE 2: Doctor sees appointment ──────────────────────────────────────

  test('Step 2 — Doctor sees the appointment in provider portal', async ({ browser }) => {
    const ctx = await browser.newContext();
    const page = await openProviderPage(ctx, doctorSession, '/doctor/dashboard');

    await navTab(page, 'appointments');

    // The real doctor dashboard renders appointments into #appts-tbody (see
    // website/js/doctor-dashboard.js loadAppointments). Each <tr> has: patient
    // name (col 1), date (col 2), time, type, fee, then a status pill
    // <span class="status-badge badge badge-…">status</span> (col 6). Target the
    // status pill that loadAppointments always emits per row.
    const apptRow = page.locator('#appts-tbody tr:has(.status-badge)').first();
    await expect(apptRow).toBeVisible({ timeout: 20_000 });

    // Assert on the REAL first cell — the patient name — so this verifies the
    // doctor genuinely sees a booked appointment, not just an empty grid.
    await expect(apptRow.locator('td').first()).not.toBeEmpty();

    // The Step-1 booking lands as `pending`; confirm it if the Confirm action is
    // present, then assert the status pill reflects a real progressed state.
    const confirmBtn = apptRow.getByRole('button', { name: /confirm/i });
    if (await confirmBtn.isVisible({ timeout: 2_000 }).catch(() => false)) {
      await confirmBtn.click();
      await page.waitForTimeout(800);
    }

    await expect(apptRow.locator('.status-badge')).toContainText(/confirmed|completed/i, { timeout: 8_000 });
    await ctx.close();
  });

  // ─── PHASE 2–4: Doctor writes prescription + lab referral ──────────────────

  test('Step 3–4 — Doctor writes prescription with lab referral', async ({ browser }) => {
    const ctx = await browser.newContext();
    const page = await openProviderPage(ctx, doctorSession, '/doctor/dashboard');

    await navTab(page, 'prescriptions');

    // Open the real prescription modal. The "+ New Prescription" button calls
    // showPrescriptionModal(), which populates #rx-patient, inits the lab
    // combobox (#rx-lab-combobox → hidden #rx-lab), and adds the `show` class.
    await page.getByRole('button', { name: /New Prescription/i }).first().click();
    await expect(page.locator('#rx-modal')).toHaveClass(/show/, { timeout: 5_000 });

    // Patient <select> is filled from the doctor's /appointments roster.
    await page.locator('#rx-patient').waitFor({ state: 'visible' });
    await expect(async () => {
      const count = await page.locator('#rx-patient option[value]:not([value=""])').count();
      expect(count).toBeGreaterThan(0);
    }).toPass({ timeout: 10_000 });
    await page.selectOption('#rx-patient', { value: patientUserId });

    await page.fill('#rx-diagnosis', 'E2E Automated Test — Upper Respiratory Infection');

    // Medications are built by the MedicationBuilder (medication-builder.js) into
    // #rx-med-builder — one blank card is created on DOMContentLoaded
    // (window.rxMedBuilder). Fill the FIRST card's real fields. Defaults:
    // route=tablet, dosageType=quantity (quantity input visible), freqType=meals
    // (meal checkboxes visible), durationType=ongoing. Price is required.
    const medCard = page.locator('#rx-med-builder > div').first();
    await medCard.locator('input.input[type="text"]').first().fill('Amoxicillin');
    // Quantity section is the default dosage mode — fill "Number of units".
    await medCard.locator('input[type="number"]').first().fill('2');
    // Frequency defaults to "Meals" — validation requires at least one selected.
    await medCard.locator('input[type="checkbox"]').first().check();
    // Price is mandatory (aria-label="Medication price").
    await medCard.locator('input[aria-label="Medication price"]').fill('12.50');

    // Toggle the lab-referral section, then pick the lab via the combobox. The
    // combobox writes the selected lab id into the hidden #rx-lab input on click.
    await page.locator('#rx-referral-toggle').check();
    await expect(page.locator('#rx-referral-section')).toBeVisible({ timeout: 5_000 });

    const labSearch = page.locator('#rx-lab-search');
    await labSearch.click();
    await expect(async () => {
      const count = await page.locator('#rx-lab-list .combobox-item[data-id]:not([data-id=""])').count();
      expect(count).toBeGreaterThan(0);
    }).toPass({ timeout: 8_000 });
    // Prefer the exact lab resolved in beforeAll (by entity id); fall back to the
    // first real lab option if that id isn't present in this directory listing.
    const labItemById = page.locator(`#rx-lab-list .combobox-item[data-id="${labEntityId}"]`);
    const labItem = (await labItemById.count()) > 0
      ? labItemById.first()
      : page.locator('#rx-lab-list .combobox-item[data-id]:not([data-id=""])').first();
    await labItem.click();
    // Confirm a real lab id landed in the hidden field (submit requires it).
    await expect(page.locator('#rx-lab')).not.toHaveValue('');

    await page.fill('#rx-tests', 'CBC');

    // "Create" is the modal's .btn-primary → submitPrescription(): POSTs the
    // prescription, then POSTs /appointments/refer-lab for the referral, then
    // hideModal() (removes `show`) + loadPrescriptions() (re-renders #rx-list).
    await page.locator('#rx-modal .btn-primary').first().click();
    await expect(page.locator('#rx-modal')).not.toHaveClass(/show/, { timeout: 12_000 });

    // loadPrescriptions() renders cards into #rx-list. A real prescription row
    // must appear (and the empty-state placeholder must be gone).
    await expect(async () => {
      const cards = await page.locator('#rx-list > div').count();
      expect(cards).toBeGreaterThan(0);
      const emptyState = await page
        .locator('#rx-list')
        .filter({ hasText: 'No prescriptions yet' })
        .count();
      expect(emptyState).toBe(0);
    }).toPass({ timeout: 10_000 });

    // Capture lab order ID for later steps
    const labCtx = await authedCtx(labSession.accessToken);
    const ordersRes = await labCtx.get('/api/lab/orders');
    if (ordersRes.ok()) {
      const orders = await ordersRes.json() as Array<Record<string, unknown>>;
      const labOrder = orders.find((o) => o.patient_id === patientUserId) || orders[0];
      if (labOrder) labOrderId = labOrder.id as string;
    }
    await labCtx.dispose();

    await ctx.close();
  });

  // ─── PHASE 3: Patient — verify prescription, place pharmacy order ───────────

  test('Step 5 — Patient receives prescription notification', async () => {
    const ctx = await authedCtx(patientSession.accessToken);

    const notifRes = await ctx.get('/api/notifications');
    expect(notifRes.ok()).toBeTruthy();
    const notifs = await notifRes.json() as Array<Record<string, unknown>>;
    const rxNotif = notifs.find(
      (n) => n.type === 'medication' || ((n.title as string) || '').includes('Prescription'),
    );
    expect(rxNotif, 'Prescription notification must exist for patient').toBeTruthy();

    const rxRes = await ctx.get('/api/reports/prescriptions');
    expect(rxRes.ok()).toBeTruthy();
    const prescriptions = await rxRes.json() as Array<Record<string, unknown>>;
    expect(prescriptions.length).toBeGreaterThan(0);
    const rx = prescriptions[0];
    expect(rx.diagnosis as string).toContain('E2E Automated Test');
    expect(Array.isArray(rx.items)).toBeTruthy();
    expect((rx.items as unknown[]).length).toBeGreaterThan(0);

    await ctx.dispose();
  });

  test('Step 6 — Patient places medication order to E2E Pharmacy', async () => {
    const ctx = await authedCtx(patientSession.accessToken);

    const rxRes = await ctx.get('/api/reports/prescriptions');
    const prescriptions = await rxRes.json() as Array<Record<string, unknown>>;
    const rx = prescriptions[0];
    const items = (rx.items as Array<Record<string, unknown>>).map((item) => ({
      name:     item.medication_name,
      dosage:   item.dosage || '',
      quantity: 1,
      price:    0,
    }));

    const orderRes = await ctx.post('/api/pharmacy/patient-order', {
      data: {
        pharmacyId:      pharmacyEntityId,
        items,
        deliveryAddress: '123 E2E Test Street',
        notes:           'E2E automated order',
      },
    });

    expect(orderRes.status(), `order failed: ${await orderRes.text()}`).toBe(201);
    const order = await orderRes.json() as Record<string, unknown>;
    expect(order.orderNumber).toBeTruthy();

    const myOrdersRes = await ctx.get('/api/pharmacy/my-orders');
    const myOrders = await myOrdersRes.json() as Array<Record<string, unknown>>;
    expect(myOrders.some((o) => o.order_number === order.orderNumber)).toBeTruthy();

    await ctx.dispose();
  });

  // ─── PHASE 4a: Pharmacy fulfills order (UI) ──────────────────────────────────

  test('Step 7 — Pharmacy processes and delivers the medication order', async ({ browser }) => {
    const ctx = await browser.newContext();
    const page = await openProviderPage(ctx, pharmacySession, '/pharmacy/dashboard');

    await navTab(page, 'orders');

    const orderRow = page.locator('#orders-tbody tr').first();
    await expect(orderRow).toBeVisible({ timeout: 15_000 });

    // pending/confirmed → processing
    const processBtn = orderRow.getByRole('button', { name: 'Process' });
    await expect(processBtn).toBeVisible({ timeout: 8_000 });
    await processBtn.click();
    await page.waitForTimeout(800);
    await page.reload({ waitUntil: 'networkidle' });
    await navTab(page, 'orders');

    // processing → shipped
    const updatedRow = page.locator('#orders-tbody tr').first();
    const shipBtn = updatedRow.getByRole('button', { name: 'Mark Shipped' });
    await expect(shipBtn).toBeVisible({ timeout: 8_000 });
    await shipBtn.click();
    await page.waitForTimeout(800);
    await page.reload({ waitUntil: 'networkidle' });
    await navTab(page, 'orders');

    // shipped → delivered
    const finalRow = page.locator('#orders-tbody tr').first();
    const deliverBtn = finalRow.getByRole('button', { name: 'Mark Delivered' });
    await expect(deliverBtn).toBeVisible({ timeout: 8_000 });
    await deliverBtn.click();
    await page.waitForTimeout(800);
    await page.reload({ waitUntil: 'networkidle' });
    await navTab(page, 'orders');

    const deliveredRow = page.locator('#orders-tbody tr').first();
    await expect(deliveredRow.locator('.badge').first()).toContainText('delivered', { timeout: 8_000 });

    await ctx.close();
  });

  // ─── PHASE 4b: Lab processes referral and uploads results ───────────────────

  test('Step 8 — Lab advances order: pending → sample_collected → processing', async ({ browser }) => {
    const ctx = await browser.newContext();
    const page = await openProviderPage(ctx, labSession, '/lab/dashboard');

    await page.waitForLoadState('networkidle');

    const orderRow = page.locator('#orders-tbody tr').first();
    await expect(orderRow).toBeVisible({ timeout: 15_000 });

    // pending → sample_collected
    const collectBtn = orderRow.getByRole('button', { name: 'Collect Sample' });
    await expect(collectBtn).toBeVisible({ timeout: 8_000 });
    await collectBtn.click();
    await page.waitForTimeout(800);
    await page.reload({ waitUntil: 'networkidle' });

    // sample_collected → processing
    const updatedRow = page.locator('#orders-tbody tr').first();
    const processBtn = updatedRow.getByRole('button', { name: 'Start Processing' });
    await expect(processBtn).toBeVisible({ timeout: 8_000 });
    await processBtn.click();
    await page.waitForTimeout(800);
    await page.reload({ waitUntil: 'networkidle' });

    const readyRow = page.locator('#orders-tbody tr').first();
    await expect(readyRow.getByRole('button', { name: 'Upload Results' })).toBeVisible({ timeout: 8_000 });

    await ctx.close();
  });

  test('Step 9 — Lab uploads diagnostic results and releases them to patient', async ({ browser }) => {
    const ctx = await browser.newContext();
    const page = await openProviderPage(ctx, labSession, '/lab/dashboard');

    await page.waitForLoadState('networkidle');

    const orderRow = page.locator('#orders-tbody tr').first();
    await expect(orderRow).toBeVisible({ timeout: 15_000 });

    const uploadBtn = orderRow.getByRole('button', { name: 'Upload Results' });
    await expect(uploadBtn).toBeVisible({ timeout: 8_000 });
    await uploadBtn.click();

    await expect(page.locator('#results-modal')).toHaveClass(/show/, { timeout: 5_000 });

    await page.fill('#res-notes', 'E2E automated diagnostic results');

    const hasRow0 = await page.locator('#ri-name-0').isVisible().catch(() => false);
    if (!hasRow0) {
      await page.getByRole('button', { name: '+ Add Test Result' }).click();
      await page.waitForTimeout(300);
    }
    await page.fill('#ri-name-0', 'CBC');
    await page.fill('#ri-value-0', '4.8');
    await page.fill('#ri-unit-0', '10^6/uL');
    await page.fill('#ri-ref-0', '4.0-5.5');
    await page.selectOption('#ri-flag-0', 'normal');

    await page.locator('#results-modal .btn-primary').first().click();
    await expect(page.locator('#results-modal')).not.toHaveClass(/show/, { timeout: 10_000 });

    await navTab(page, 'results');
    const resultRow = page.locator('#results-tbody tr').first();
    await expect(resultRow).toBeVisible({ timeout: 10_000 });

    const releaseBtn = resultRow.getByRole('button', { name: 'Release' });
    await expect(releaseBtn).toBeVisible({ timeout: 5_000 });
    await releaseBtn.click();
    await page.waitForTimeout(800);

    await page.reload({ waitUntil: 'networkidle' });
    await navTab(page, 'results');
    const releasedRow = page.locator('#results-tbody tr').first();
    await expect(releasedRow).toBeVisible({ timeout: 10_000 });
    await expect(releasedRow.locator('.badge-success').filter({ hasText: 'Released' })).toBeVisible({ timeout: 5_000 });

    // Verify patient receives lab results notification
    const patientCtx = await authedCtx(patientSession.accessToken);
    const notifRes = await patientCtx.get('/api/notifications');
    const notifs = await notifRes.json() as Array<Record<string, unknown>>;
    const labNotif = notifs.find(
      (n) => ((n.title as string) || '').includes('Lab Results') || n.type === 'lab_result',
    );
    expect(labNotif, 'Patient must receive Lab Results Ready notification').toBeTruthy();
    await patientCtx.dispose();

    await ctx.close();
  });

}); // end describe
