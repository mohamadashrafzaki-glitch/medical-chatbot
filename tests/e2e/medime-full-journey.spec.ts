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

import { test, expect, request, APIRequestContext, Browser, BrowserContext, Page } from '@playwright/test';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import { ensureTestAccounts, TEST_EMAILS, TEST_PASSWORD, Role } from './fixtures/seed';
import { loginViaApi, seedSession, Session } from './fixtures/auth';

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

const PROVIDER_URL = process.env.PROVIDER_URL || 'http://localhost:3001';
const API_URL      = process.env.API_URL      || 'http://localhost:3000';

// Tomorrow in YYYY-MM-DD for appointment
const tomorrow = new Date();
tomorrow.setDate(tomorrow.getDate() + 1);
const APPT_DATE = tomorrow.toISOString().split('T')[0];
const APPT_TIME = '10:00';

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

  test.beforeAll(async ({ browser }) => {
    // 1. Create all test accounts (idempotent)
    await ensureTestAccounts();

    // 2. Login as all roles
    adminSession    = await loginViaApi('admin');
    patientSession  = await loginViaApi('patient');
    doctorSession   = await loginViaApi('doctor');
    pharmacySession = await loginViaApi('pharmacy');
    labSession      = await loginViaApi('lab');

    patientUserId = patientSession.user.id;
    doctorUserId  = doctorSession.user.id;

    const adminApi = await authedCtx(adminSession.accessToken);

    // 3. Resolve doctor entity_id via paginated admin users list
    const adminUsersRes = await adminApi.get('/api/admin/users?role=doctor&limit=100');
    expect(adminUsersRes.ok()).toBeTruthy();
    const adminUsersBody = await adminUsersRes.json() as any;
    const adminUsers: any[] = Array.isArray(adminUsersBody)
      ? adminUsersBody
      : (adminUsersBody.users || []);
    const e2eDocUser = adminUsers.find((u: any) => u.email === TEST_EMAILS.doctor);
    expect(e2eDocUser, 'E2E Doctor must exist in admin user list').toBeTruthy();
    doctorEntityId = e2eDocUser.entity_id;
    expect(doctorEntityId, 'E2E Doctor must have an entity_id').toBeTruthy();

    // 4. Verify the E2E doctor's license
    const verifyRes = await adminApi.put(`/api/admin/verify-license/${doctorUserId}`, {
      data: { status: 'verified', entityType: 'doctor' },
    });
    const verifyStatus = verifyRes.status();
    if (verifyStatus !== 200 && verifyStatus !== 204) {
      console.warn(`verify-license returned ${verifyStatus}: ${await verifyRes.text()}`);
    }

    // 5. Resolve lab entity ID
    const labDirRes = await adminApi.get('/api/lab/directory');
    const labs = await labDirRes.json() as any[];
    const e2eLab = labs.find((l: any) => l.name === 'E2E Lab');
    expect(e2eLab, 'E2E Lab must be in directory').toBeTruthy();
    labEntityId = e2eLab.id;

    // 6. Resolve pharmacy entity ID
    const pharmDirRes = await adminApi.get('/api/pharmacy/directory');
    const pharmacies = await pharmDirRes.json() as any[];
    const e2ePharmacy = pharmacies.find((p: any) => p.name === 'E2E Pharmacy');
    expect(e2ePharmacy, 'E2E Pharmacy must be in directory').toBeTruthy();
    pharmacyEntityId = e2ePharmacy.id;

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

    const res = await ctx.post('/api/appointments/book', {
      data: {
        doctorId:        doctorEntityId,
        appointmentDate: APPT_DATE,
        startTime:       APPT_TIME,
        appointmentType: 'Consultation',
        notes:           'E2E automated test appointment',
      },
    });

    expect(res.status(), `booking failed: ${await res.text()}`).toBe(201);
    const body = await res.json();
    appointmentId = body.id;
    expect(appointmentId).toBeTruthy();
    await ctx.dispose();
  });

  // ─── PHASE 2: Doctor sees appointment ──────────────────────────────────────

  test('Step 2 — Doctor sees the appointment in provider portal', async ({ browser }) => {
    const ctx = await browser.newContext();
    // Live nginx rewrites /dashboard/doctor.html → /doctor/dashboard
    const page = await openProviderPage(ctx, doctorSession, '/doctor/dashboard');

    await navTab(page, 'appointments');

    // Wait for an actual appointment row (not the "No appointments" placeholder)
    const apptRow = page.locator('#appt-tbody tr:has(.badge)').first();
    await expect(apptRow).toBeVisible({ timeout: 20_000 });

    // Booking route inserts as 'confirmed'; if pending, confirm it
    const confirmBtn = apptRow.getByRole('button', { name: /confirm/i });
    if (await confirmBtn.isVisible({ timeout: 2_000 }).catch(() => false)) {
      await confirmBtn.click();
      await page.waitForTimeout(800);
    }

    await expect(apptRow.locator('.badge')).toContainText(/confirmed|completed/i, { timeout: 8_000 });
    await ctx.close();
  });

  // ─── PHASE 2–4: Doctor writes prescription + lab referral ──────────────────

  test('Step 3–4 — Doctor writes prescription with lab referral', async ({ browser }) => {
    const ctx = await browser.newContext();
    const page = await openProviderPage(ctx, doctorSession, '/doctor/dashboard');

    await navTab(page, 'prescriptions');

    // Open prescription modal — button text in live HTML is "➕ New Prescription"
    await page.getByRole('button', { name: /New Prescription/i }).first().click();
    await expect(page.locator('#rx-modal')).toHaveClass(/show/, { timeout: 5_000 });

    // Wait for patient select options to load
    await page.locator('#rx-patient').waitFor({ state: 'visible' });
    await expect(async () => {
      const count = await page.locator('#rx-patient option[value]:not([value=""])').count();
      expect(count).toBeGreaterThan(0);
    }).toPass({ timeout: 10_000 });
    await page.selectOption('#rx-patient', { value: patientUserId });

    // Fill diagnosis and symptoms (symptoms optional but must be non-empty if sent)
    await page.fill('#rx-diagnosis', 'E2E Automated Test — Upper Respiratory Infection');
    await page.fill('#rx-symptoms', 'Cough, sore throat, mild fever');

    // openRxModal() auto-calls addMedRow() — modal opens with one row already present
    const medRow = page.locator('#rx-med-rows > div').first();
    await medRow.locator('.rx-med-name').fill('Amoxicillin');
    await medRow.locator('.rx-med-dosage').selectOption('500mg');
    await medRow.locator('.rx-med-freq').selectOption('Three Times Daily');
    await medRow.locator('.rx-med-duration').selectOption('7 days');

    // Enable lab referral section — checkbox ID is #rx-include-lab
    await page.locator('#rx-include-lab').check();
    await expect(page.locator('#rx-lab-section')).toBeVisible({ timeout: 5_000 });

    // Wait for lab options, then select E2E Lab — select ID is #rx-lab-id
    await expect(async () => {
      const count = await page.locator('#rx-lab-id option[value]:not([value=""])').count();
      expect(count).toBeGreaterThan(0);
    }).toPass({ timeout: 8_000 });
    const labOption = page.locator('#rx-lab-id option').filter({ hasText: 'E2E Lab' });
    const labVal = await labOption.getAttribute('value');
    expect(labVal).toBeTruthy();
    await page.selectOption('#rx-lab-id', labVal!);

    // Enter custom test in #rx-custom-test input
    await page.fill('#rx-custom-test', 'CBC');

    // Submit prescription
    await page.locator('#rx-modal .btn-primary').first().click();
    await expect(page.locator('#rx-modal')).not.toHaveClass(/show/, { timeout: 12_000 });

    // Verify prescription row appeared in table
    await expect(async () => {
      const rows = await page.locator('#rx-tbody tr').count();
      expect(rows).toBeGreaterThan(0);
      const emptyCell = await page.locator('#rx-tbody td').filter({ hasText: 'No prescriptions found' }).count();
      expect(emptyCell).toBe(0);
    }).toPass({ timeout: 10_000 });

    // Capture lab order ID for later steps
    const labCtx = await authedCtx(labSession.accessToken);
    const ordersRes = await labCtx.get('/api/lab/orders');
    if (ordersRes.ok()) {
      const orders = await ordersRes.json() as any[];
      const labOrder = orders.find((o: any) => o.patient_id === patientUserId) || orders[0];
      if (labOrder) labOrderId = labOrder.id;
    }
    await labCtx.dispose();

    await ctx.close();
  });

  // ─── PHASE 3: Patient — verify prescription, place pharmacy order ───────────

  test('Step 5 — Patient receives prescription notification', async () => {
    const ctx = await authedCtx(patientSession.accessToken);

    const notifRes = await ctx.get('/api/notifications');
    expect(notifRes.ok()).toBeTruthy();
    const notifs = await notifRes.json() as any[];
    const rxNotif = notifs.find(
      (n: any) => n.type === 'medication' || (n.title || '').includes('Prescription'),
    );
    expect(rxNotif, 'Prescription notification must exist for patient').toBeTruthy();

    const rxRes = await ctx.get('/api/reports/prescriptions');
    expect(rxRes.ok()).toBeTruthy();
    const prescriptions = await rxRes.json() as any[];
    expect(prescriptions.length).toBeGreaterThan(0);
    const rx = prescriptions[0];
    expect(rx.diagnosis).toContain('E2E Automated Test');
    expect(Array.isArray(rx.items)).toBeTruthy();
    expect(rx.items.length).toBeGreaterThan(0);

    await ctx.dispose();
  });

  test('Step 6 — Patient places medication order to E2E Pharmacy', async () => {
    const ctx = await authedCtx(patientSession.accessToken);

    const rxRes = await ctx.get('/api/reports/prescriptions');
    const prescriptions = await rxRes.json() as any[];
    const rx = prescriptions[0];
    const items = (rx.items as any[]).map((item: any) => ({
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
    const order = await orderRes.json();
    expect(order.orderNumber).toBeTruthy();

    const myOrdersRes = await ctx.get('/api/pharmacy/my-orders');
    const myOrders = await myOrdersRes.json() as any[];
    expect(myOrders.some((o: any) => o.order_number === order.orderNumber)).toBeTruthy();

    await ctx.dispose();
  });

  // ─── PHASE 4a: Pharmacy fulfills order (UI) ──────────────────────────────────

  test('Step 7 — Pharmacy processes and delivers the medication order', async ({ browser }) => {
    const ctx = await browser.newContext();
    // Live nginx rewrites /dashboard/pharmacy.html → /pharmacy/dashboard
    const page = await openProviderPage(ctx, pharmacySession, '/pharmacy/dashboard');

    // Overview is the default tab — navigate to Orders
    await navTab(page, 'orders');

    const orderRow = page.locator('#orders-tbody tr').first();
    await expect(orderRow).toBeVisible({ timeout: 15_000 });

    // ── pending/confirmed → processing ──
    const processBtn = orderRow.getByRole('button', { name: 'Process' });
    await expect(processBtn).toBeVisible({ timeout: 8_000 });
    await processBtn.click();
    await page.waitForTimeout(800);
    await page.reload({ waitUntil: 'networkidle' });
    await navTab(page, 'orders');

    // ── processing → shipped — live button text is "Mark Shipped" ──
    const updatedRow = page.locator('#orders-tbody tr').first();
    const shipBtn = updatedRow.getByRole('button', { name: 'Mark Shipped' });
    await expect(shipBtn).toBeVisible({ timeout: 8_000 });
    await shipBtn.click();
    await page.waitForTimeout(800);
    await page.reload({ waitUntil: 'networkidle' });
    await navTab(page, 'orders');

    // ── shipped → delivered — live button text is "Mark Delivered" ──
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
    // Live nginx rewrites /dashboard/lab.html → /lab/dashboard
    const page = await openProviderPage(ctx, labSession, '/lab/dashboard');

    // Orders tab is active by default in lab dashboard
    await page.waitForLoadState('networkidle');

    const orderRow = page.locator('#orders-tbody tr').first();
    await expect(orderRow).toBeVisible({ timeout: 15_000 });

    // ── pending → sample_collected — live button text is "Collect Sample" ──
    const collectBtn = orderRow.getByRole('button', { name: 'Collect Sample' });
    await expect(collectBtn).toBeVisible({ timeout: 8_000 });
    await collectBtn.click();
    await page.waitForTimeout(800);
    await page.reload({ waitUntil: 'networkidle' });

    // ── sample_collected → processing ──
    const updatedRow = page.locator('#orders-tbody tr').first();
    const processBtn = updatedRow.getByRole('button', { name: 'Start Processing' });
    await expect(processBtn).toBeVisible({ timeout: 8_000 });
    await processBtn.click();
    await page.waitForTimeout(800);
    await page.reload({ waitUntil: 'networkidle' });

    // Row should now show Upload Results button (processing state)
    const readyRow = page.locator('#orders-tbody tr').first();
    await expect(readyRow.getByRole('button', { name: 'Upload Results' })).toBeVisible({ timeout: 8_000 });

    await ctx.close();
  });

  test('Step 9 — Lab uploads diagnostic results and releases them to patient', async ({ browser }) => {
    const ctx = await browser.newContext();
    const page = await openProviderPage(ctx, labSession, '/lab/dashboard');

    await page.waitForLoadState('networkidle');

    // Open Upload Results modal
    const orderRow = page.locator('#orders-tbody tr').first();
    await expect(orderRow).toBeVisible({ timeout: 15_000 });

    const uploadBtn = orderRow.getByRole('button', { name: 'Upload Results' });
    await expect(uploadBtn).toBeVisible({ timeout: 8_000 });
    await uploadBtn.click();

    await expect(page.locator('#results-modal')).toHaveClass(/show/, { timeout: 5_000 });

    // Notes
    await page.fill('#res-notes', 'E2E automated diagnostic results');

    // Result items use indexed IDs: #ri-name-0, #ri-value-0, #ri-unit-0, #ri-ref-0, #ri-flag-0
    // If no rows were pre-populated from order tests, add one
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

    // Submit results — button text is "Upload Results"
    await page.locator('#results-modal .btn-primary').first().click();
    await expect(page.locator('#results-modal')).not.toHaveClass(/show/, { timeout: 10_000 });

    // ── Release results via Results tab ──
    await navTab(page, 'results');
    const resultRow = page.locator('#results-tbody tr').first();
    await expect(resultRow).toBeVisible({ timeout: 10_000 });

    // Live button text is "Release" (not "Release to Patient")
    const releaseBtn = resultRow.getByRole('button', { name: 'Release' });
    await expect(releaseBtn).toBeVisible({ timeout: 5_000 });
    await releaseBtn.click();
    await page.waitForTimeout(800);

    await page.reload({ waitUntil: 'networkidle' });
    await navTab(page, 'results');
    const releasedRow = page.locator('#results-tbody tr').first();
    await expect(releasedRow).toBeVisible({ timeout: 10_000 });
    await expect(releasedRow.locator('.badge-success').filter({ hasText: 'Released' })).toBeVisible({ timeout: 5_000 });

    // ── Verify patient receives lab results notification ──
    const patientCtx = await authedCtx(patientSession.accessToken);
    const notifRes = await patientCtx.get('/api/notifications');
    const notifs = await notifRes.json() as any[];
    const labNotif = notifs.find(
      (n: any) => (n.title || '').includes('Lab Results') || n.type === 'lab_result',
    );
    expect(labNotif, 'Patient must receive Lab Results Ready notification').toBeTruthy();
    await patientCtx.dispose();

    await ctx.close();
  });

}); // end describe
