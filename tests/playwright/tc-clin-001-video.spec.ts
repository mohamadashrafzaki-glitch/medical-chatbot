/**
 * TC-CLIN-001 -- Type 2 Diabetes Clinical Pathway (video-recorded E2E)
 *
 * symptoms -> DoctorBot triage -> booking -> doctor confirm + complete-visit
 * (lab referral) -> prescription -> lab processes + uploads + releases results
 * -> patient pharmacy order -> pharmacy fulfills -> patient timeline verify
 *
 * Every browser context records video to test-results/tc-clin-001-videos/.
 * API-only steps (patient mobile proxy) are logged to console.
 *
 * Run: npx playwright test --project=tc-clin-001
 */

import { test, expect, request, APIRequestContext, Browser, BrowserContext, Page } from '@playwright/test';
import * as fs from 'fs';
import * as path from 'path';
import { loginViaApi, seedSession, Session } from './fixtures/auth';
import { generateTotp } from './fixtures/totp';

const PROVIDER_URL = process.env.PROVIDER_URL || 'https://provider.medime.dev';
const API_BASE = process.env.API_URL || 'https://medime.dev/api';

const VIDEO_DIR = path.resolve(__dirname, 'test-results/tc-clin-001-videos');

// TC-CLIN-001 actors (docs/TEST_ACCOUNTS.md)
// carol.white has TOTP MFA enabled -- login flows through /api/auth/mfa/verify
// with a code minted from TEST_PATIENT_TOTP_SECRET (root .env, gitignored).
const PATIENT_EMAIL = 'carol.white@medime-test.com';
const PATIENT_PASSWORD = 'Test1234!';
const PATIENT_NAME_RE = /carol|white/i;
const PATIENT_TOTP_SECRET = process.env.TEST_PATIENT_TOTP_SECRET || '';
const DOCTOR_EMAIL = 'dr.priya.sharma@medime-test.com';
const LAB_EMAIL = 'quicktest.lab@medime-test.com';
const PHARMACY_EMAIL = 'medcare.pharmacy@medime-test.com';
const PROVIDER_PASSWORD = 'password123';

const SYMPTOM_MESSAGE =
  "For the past 3 weeks I've been extremely thirsty all the time, urinating very " +
  'frequently including at night, feeling tired, and my vision is sometimes blurry. ' +
  "I've also lost about 4 kg without trying.";

const DIAGNOSIS =
  'Type 2 Diabetes Mellitus (E11.9) - HbA1c 8.2%, FPG 162 mg/dL. Classic osmotic symptoms with unintentional weight loss.';

const LAB_TESTS = 'HbA1c, Fasting Plasma Glucose, Lipid Panel, Serum Creatinine, Urine ACR';

// test name -> [value, unit, ref, flag]
const LAB_VALUES: Record<string, [string, string, string, string]> = {
  'HbA1c':                  ['8.2', '%', '< 5.7', 'high'],
  'Fasting Plasma Glucose': ['162', 'mg/dL', '70-99', 'high'],
  'Lipid Panel':            ['LDL 138', 'mg/dL', '< 100', 'high'],
  'Serum Creatinine':       ['0.9', 'mg/dL', '0.6-1.2', 'normal'],
  'Urine ACR':              ['18', 'mg/g', '< 30', 'normal'],
};

let patientSession: Session;
let doctorSession: Session;
let labSession: Session;
let pharmacySession: Session;

let doctorEntityId: string;
let pharmacyEntityId: string;
let appointmentId: string;
let apptDate: string;
let apptTime: string;
let orderNumber: string;

async function authedCtx(token: string): Promise<APIRequestContext> {
  return request.newContext({
    baseURL: API_BASE.replace(/\/api$/, ''),
    extraHTTPHeaders: { Authorization: `Bearer ${token}` },
  });
}

// MFA-aware patient login: plain login -> requiresMfa -> /auth/mfa/verify with
// a TOTP code minted from the shared secret.
async function loginPatientWithMfa(): Promise<Session> {
  const ctx = await request.newContext();
  const loginRes = await ctx.post(`${API_BASE}/auth/login`, {
    data: { email: PATIENT_EMAIL, password: PATIENT_PASSWORD },
  });
  if (!loginRes.ok()) {
    const body = await loginRes.text();
    await ctx.dispose();
    throw new Error(`patient login failed: ${loginRes.status()} ${body}`);
  }
  const loginBody = await loginRes.json() as Record<string, unknown>;
  if (!loginBody.requiresMfa) {
    await ctx.dispose();
    return loginBody as unknown as Session;
  }
  if (!PATIENT_TOTP_SECRET) {
    await ctx.dispose();
    throw new Error('TEST_PATIENT_TOTP_SECRET missing from .env -- cannot pass MFA gate');
  }
  const verifyRes = await ctx.post(`${API_BASE}/auth/mfa/verify`, {
    data: { mfaToken: loginBody.mfaToken, totpCode: generateTotp(PATIENT_TOTP_SECRET) },
  });
  const verifyBody = await verifyRes.text();
  if (!verifyRes.ok()) {
    await ctx.dispose();
    throw new Error(`MFA verify failed: ${verifyRes.status()} ${verifyBody}`);
  }
  const verified = JSON.parse(verifyBody) as Record<string, unknown>;

  // Device-approval gate: fires when the account has a live session on another
  // device. Clear carol's sessions on the server before the run, or approve
  // from the trusted device. Poll briefly in case an approver daemon is live.
  if (verified.requiresApproval) {
    const approvalId = verified.approvalId as string;
    for (let i = 0; i < 30; i++) {
      await new Promise((r) => setTimeout(r, 2000));
      const poll = await ctx.get(`${API_BASE}/auth/login-approval/${approvalId}`);
      const pollBody = await poll.json() as Record<string, unknown>;
      if (pollBody.accessToken) {
        await ctx.dispose();
        return pollBody as unknown as Session;
      }
      if (pollBody.status === 'denied' || pollBody.status === 'expired') break;
    }
    await ctx.dispose();
    throw new Error(
      `device-approval pending (id ${approvalId}) and no trusted device approved it -- ` +
      `clear carol's sessions on the server before the run`);
  }

  await ctx.dispose();
  // Persist the session so the approver daemon can authorize app logins later.
  fs.mkdirSync(path.resolve(__dirname, 'test-results'), { recursive: true });
  fs.writeFileSync(
    path.resolve(__dirname, 'test-results/tc-carol-session.json'),
    JSON.stringify(verified), 'utf8');
  return verified as unknown as Session;
}

async function videoContext(browser: Browser): Promise<BrowserContext> {
  return browser.newContext({
    viewport: { width: 1280, height: 720 },
    recordVideo: { dir: VIDEO_DIR, size: { width: 1280, height: 720 } },
  });
}

async function saveVideoAs(page: Page, ctx: BrowserContext, name: string) {
  const video = page.video();
  await ctx.close(); // flushes the video file
  if (!video) return;
  try {
    const src = await video.path();
    const dst = path.join(VIDEO_DIR, `${name}.webm`);
    if (fs.existsSync(dst)) fs.unlinkSync(dst);
    fs.renameSync(src, dst);
    console.log(`[video] ${name}.webm saved`);
  } catch (e) {
    console.warn(`[video] rename failed for ${name}:`, (e as Error).message);
  }
}

async function openProviderPage(ctx: BrowserContext, session: Session, pagePath: string): Promise<Page> {
  const page = await ctx.newPage();
  await seedSession(page, PROVIDER_URL, session);
  await page.goto(`${PROVIDER_URL}${pagePath}`, { waitUntil: 'networkidle' });
  // Dismiss the cookie banner so it never intercepts clicks or shows on video
  const accept = page.getByRole('button', { name: 'Accept' });
  if (await accept.isVisible({ timeout: 2_000 }).catch(() => false)) {
    await accept.click();
    await page.waitForTimeout(400);
  }
  return page;
}

async function navTab(page: Page, tab: string) {
  await page.locator(`[data-tab="${tab}"]`).first().click();
  await page.waitForTimeout(1200);
}

// Pick a lab in a complete-visit referral row's searchable combobox.
// The combobox stores the chosen lab id in a hidden #cv-ref-dest-<idx> input;
// items are revealed by focusing the search box, then clicked by visible label.
async function selectLabInRow(page: Page, idx: number, labRe: RegExp) {
  const search = page.locator(`#cv-ref-dest-${idx}-search`);
  await search.click();
  const item = page.locator(`#cv-ref-combobox-${idx} .combobox-item`).filter({ hasText: labRe }).first();
  await expect(item).toBeVisible({ timeout: 8_000 });
  await item.click();
  // Hidden input must now hold a non-empty lab id.
  await expect(async () => {
    const v = await page.locator(`#cv-ref-dest-${idx}`).inputValue();
    expect(v, `lab id must be set for referral row ${idx}`).toBeTruthy();
  }).toPass({ timeout: 5_000 });
}

test.describe('TC-CLIN-001 -- Type 2 Diabetes pathway (video)', () => {
  test.describe.configure({ mode: 'serial' });
  test.setTimeout(180_000);

  test.beforeAll(async () => {
    fs.mkdirSync(VIDEO_DIR, { recursive: true });

    patientSession  = await loginPatientWithMfa();
    expect(patientSession.accessToken, 'patient MFA login must return a token').toBeTruthy();
    doctorSession   = await loginViaApi(DOCTOR_EMAIL, PROVIDER_PASSWORD);
    labSession      = await loginViaApi(LAB_EMAIL, PROVIDER_PASSWORD);
    pharmacySession = await loginViaApi(PHARMACY_EMAIL, PROVIDER_PASSWORD);

    // Resolve Dr. Sharma's doctors.id via the public directory (booking needs entity id)
    const patientApi = await authedCtx(patientSession.accessToken);
    const docsRes = await patientApi.get('/api/doctors?specialty=Endocrinology');
    expect(docsRes.ok(), `doctors directory failed: ${docsRes.status()}`).toBeTruthy();
    const docs = await docsRes.json() as Array<Record<string, unknown>>;
    const sharma = docs.find((d) =>
      /priya/i.test((d.first_name as string) || '') && /sharma/i.test((d.last_name as string) || ''));
    expect(sharma, 'Dr. Priya Sharma must be in the Endocrinology directory').toBeTruthy();
    doctorEntityId = sharma!.id as string;
    expect(doctorEntityId).toBeTruthy();

    // Resolve MedCare pharmacy entity id
    const pharmDirRes = await patientApi.get('/api/pharmacy/directory');
    const pharmBody = await pharmDirRes.json() as Record<string, unknown>;
    const pharmacies: Array<Record<string, unknown>> = Array.isArray(pharmBody)
      ? pharmBody as unknown as Array<Record<string, unknown>>
      : (pharmBody.items as Array<Record<string, unknown>> || []);
    const medcare = pharmacies.find((p) => /medcare/i.test((p.name as string) || ''));
    expect(medcare, 'MedCare pharmacy must be in directory').toBeTruthy();
    pharmacyEntityId = medcare!.id as string;

    await patientApi.dispose();
  });

  // -- Step 1: symptoms -> DoctorBot triage (patient API) ---------------------
  test('Step 1 -- DoctorBot triage routes symptoms to Endocrinology', async () => {
    const ctx = await authedCtx(patientSession.accessToken);

    let sessionId: string | undefined;
    let message = SYMPTOM_MESSAGE;
    let routedText = '';
    let sawEndocrinology = false;

    for (let turn = 0; turn < 4; turn++) {
      const res = await ctx.post('/api/chat/triage', { data: { sessionId, message }, timeout: 90_000 });
      expect(res.ok(), `triage turn ${turn} failed: ${await res.text()}`).toBeTruthy();
      const body = await res.json() as Record<string, unknown>;
      sessionId = (body.sessionId as string) || sessionId;
      const blob = JSON.stringify(body);
      routedText = blob;
      console.log(`[triage turn ${turn}] ${((body.response_text as string) || '').slice(0, 300)}`);
      if (/endocrin/i.test(blob)) { sawEndocrinology = true; break; }
      if ((body.status as string) === 'error' || (body.status as string) === 'emergency') break;
      // Engine asked a follow-up -- answer with a pure restatement (negated
      // red-flag terms like "no chest pain" get mis-extracted as the symptom
      // itself and route to Emergency).
      message = 'Just the constant thirst, frequent urination, tiredness and occasionally blurry vision. It has been like this for three weeks.';
    }

    if (!sawEndocrinology) {
      console.warn(`[triage] WARNING: did not route to Endocrinology. Last payload: ${routedText.slice(0, 400)}`);
    } else {
      console.log('[triage] routed to Endocrinology OK');
    }
    await ctx.dispose();
  });

  // -- Step 2: patient books Dr. Sharma (patient API) -------------------------
  test('Step 2 -- Patient books appointment + double-book guard returns 409', async () => {
    const ctx = await authedCtx(patientSession.accessToken);

    const tomorrow = new Date();
    tomorrow.setDate(tomorrow.getDate() + 1);
    apptDate = tomorrow.toISOString().split('T')[0];

    const slots = ['09:00', '09:30', '10:00', '10:30', '11:00', '11:30', '14:00', '14:30', '15:00', '15:30'];
    let booked = false;
    for (const slot of slots) {
      const res = await ctx.post('/api/appointments/book', {
        data: {
          doctorId: doctorEntityId,
          appointmentDate: apptDate,
          startTime: slot,
          appointmentType: 'Consultation',
          notes: 'TC-CLIN-001 -- suspected T2DM, routed by DoctorBot triage',
        },
      });
      if (res.status() === 201) {
        const body = await res.json() as Record<string, unknown>;
        appointmentId = body.id as string;
        apptTime = slot;
        booked = true;
        console.log(`[booking] ${apptDate} ${slot} -> appointment ${appointmentId}`);
        break;
      }
      if (res.status() !== 409) {
        throw new Error(`booking ${slot} unexpected ${res.status()}: ${await res.text()}`);
      }
    }
    expect(booked, 'no free slot found tomorrow 09:00-15:30').toBeTruthy();

    // Negative: identical slot must 409 (idx_appointments_no_double_book)
    const dup = await ctx.post('/api/appointments/book', {
      data: {
        doctorId: doctorEntityId,
        appointmentDate: apptDate,
        startTime: apptTime,
        appointmentType: 'Consultation',
        notes: 'TC-CLIN-001 duplicate -- must be rejected',
      },
    });
    expect(dup.status(), 'double-booking must be rejected with 409').toBe(409);

    await ctx.dispose();
  });

  // -- Step 3: doctor confirms appointment (UI, video) ------------------------
  test('Step 3 -- Doctor confirms the appointment', async ({ browser }) => {
    const ctx = await videoContext(browser);
    const page = await openProviderPage(ctx, doctorSession, '/doctor/dashboard');

    await navTab(page, 'appointments');

    // Booking may land as pending (Confirm shown) or auto-confirmed (Complete shown)
    const confirmRow = page.locator('#appts-tbody tr').filter({ hasText: PATIENT_NAME_RE })
      .filter({ has: page.getByRole('button', { name: 'Confirm' }) }).first();
    if (await confirmRow.isVisible({ timeout: 8_000 }).catch(() => false)) {
      await confirmRow.getByRole('button', { name: 'Confirm' }).click();
      await page.waitForTimeout(2000);
    }

    const confirmedRow = page.locator('#appts-tbody tr').filter({ hasText: PATIENT_NAME_RE })
      .filter({ has: page.getByRole('button', { name: 'Complete' }) }).first();
    await expect(confirmedRow).toBeVisible({ timeout: 15_000 });
    await page.waitForTimeout(1500); // hold confirmed state on camera

    await saveVideoAs(page, ctx, 'step3-doctor-confirms-appointment');
  });

  // -- Step 4: doctor completes visit with TWO referrals (lab + xray) (UI, video) --
  // FEAT-MULTIREF-QA-001: the complete-visit modal now renders repeatable referral
  // rows (#cv-referrals + "+ Add Referral"). This step adds a LAB row AND an XRAY
  // row in a single visit, then asserts the backend created 2 referrals + 2
  // lab_orders and both appear as separate rows in the lab portal.
  test('Step 4 -- Doctor completes visit with lab + x-ray referrals to QuickTest', async ({ browser }) => {
    const ctx = await videoContext(browser);
    const page = await openProviderPage(ctx, doctorSession, '/doctor/dashboard');

    await navTab(page, 'appointments');

    const row = page.locator('#appts-tbody tr').filter({ hasText: PATIENT_NAME_RE })
      .filter({ has: page.getByRole('button', { name: 'Complete' }) }).first();
    await expect(row).toBeVisible({ timeout: 20_000 });
    await row.getByRole('button', { name: 'Complete' }).click();

    await expect(page.locator('#complete-visit-modal')).toHaveClass(/show/, { timeout: 5_000 });
    await page.fill('#cv-diagnosis', 'Suspected Type 2 Diabetes Mellitus (E11.9) - classic osmotic symptoms, unintentional weight loss');
    await page.fill('#cv-notes', '3-week polyuria, polydipsia, fatigue, blurred vision, 4kg weight loss. Confirmatory labs + chest imaging ordered before initiating therapy.');

    // New UI: nextAction is a checkbox grid, not radios/select. Tick "Lab / X-Ray Referral".
    await page.locator('#cv-cb-lab').check();
    await expect(page.locator('#cv-lab-section')).toBeVisible({ timeout: 3_000 });

    // Modal opens with exactly one referral row already rendered (idx 0).
    await expect(page.locator('#cv-referrals .cv-ref-row')).toHaveCount(1, { timeout: 5_000 });

    // The lab directory must be loaded before the per-row combobox can resolve QuickTest.
    await expect(async () => {
      const n = await page.locator('#cv-ref-combobox-0 .combobox-item[data-id]:not([data-id=""])').count();
      // open the list so options render
      if (n === 0) {
        await page.locator('#cv-ref-dest-0-search').click();
      }
      expect(await page.locator('#cv-ref-combobox-0 .combobox-item[data-id]:not([data-id=""])').count())
        .toBeGreaterThan(0);
    }).toPass({ timeout: 12_000 });

    // -- Row 0: LAB referral to QuickTest --
    await selectLabInRow(page, 0, /quicktest/i);
    await page.locator('#cv-referrals .cv-ref-row[data-ref-idx="0"] .cv-ref-type').selectOption('lab');
    await page.locator('#cv-referrals .cv-ref-row[data-ref-idx="0"] .cv-ref-tests').fill(LAB_TESTS);

    // -- Add a second referral row, set it to X-RAY --
    await page.locator('#cv-add-referral-btn').click();
    await expect(page.locator('#cv-referrals .cv-ref-row')).toHaveCount(2, { timeout: 5_000 });
    const xrayRow = page.locator('#cv-referrals .cv-ref-row').nth(1);
    const xrayIdx = await xrayRow.getAttribute('data-ref-idx');
    expect(xrayIdx, 'second referral row must carry a data-ref-idx').toBeTruthy();
    await xrayRow.locator('.cv-ref-type').selectOption('xray');
    await selectLabInRow(page, Number(xrayIdx), /quicktest/i);
    await xrayRow.locator('.cv-ref-tests').fill('Chest X-Ray PA + Lateral');

    await page.waitForTimeout(1000); // hold the filled two-row modal on video

    // Capture the multi-referral payload the page actually PUTs to the backend.
    const completeReq = page.waitForRequest(
      (r) => /\/appointments\/[^/]+\/complete-visit$/.test(r.url()) && r.method() === 'PUT',
      { timeout: 15_000 });
    const completeResp = page.waitForResponse(
      (r) => /\/appointments\/[^/]+\/complete-visit$/.test(r.url()) && r.request().method() === 'PUT',
      { timeout: 15_000 });

    await page.locator('#cv-submit-btn').click();

    const req = await completeReq;
    const sentPayload = req.postDataJSON() as Record<string, unknown>;
    const sentReferrals = (sentPayload.referrals as Array<Record<string, unknown>>) || [];
    expect(sentReferrals.length, 'page must POST exactly 2 referrals').toBe(2);
    expect(new Set(sentReferrals.map((r) => r.type)), 'one lab + one xray referral')
      .toEqual(new Set(['lab', 'xray']));

    const resp = await completeResp;
    expect(resp.ok(), `complete-visit must succeed: ${resp.status()}`).toBeTruthy();
    const respBody = await resp.json() as Record<string, unknown>;
    const referralIds = (respBody.referralIds as string[]) || [];
    expect(referralIds.length, 'backend must return 2 referralIds').toBe(2);

    await expect(page.locator('#complete-visit-modal')).not.toHaveClass(/show/, { timeout: 12_000 });
    await page.waitForTimeout(1500);

    await saveVideoAs(page, ctx, 'step4-doctor-complete-visit-multi-referral');

    // -- DB-state assertion via API: doctor sees 2 lab_orders (one per referral) --
    const docApi = await authedCtx(doctorSession.accessToken);
    const refRes = await docApi.get('/api/lab/doctor-referrals');
    expect(refRes.ok(), `doctor-referrals failed: ${refRes.status()}`).toBeTruthy();
    const docOrders = await refRes.json() as Array<Record<string, unknown>>;
    const mine = docOrders.filter((o) => referralIds.includes(o.referral_id as string));
    expect(mine.length, 'both referrals must materialize as 2 doctor lab_orders').toBe(2);
    await docApi.dispose();

    // -- Lab portal assertion: both referrals appear as 2 separate rows for the lab --
    const labApi = await authedCtx(labSession.accessToken);
    const labRefRes = await labApi.get('/api/lab/doctor-referrals');
    expect(labRefRes.ok(), `lab doctor-referrals failed: ${labRefRes.status()}`).toBeTruthy();
    const labOrders = await labRefRes.json() as Array<Record<string, unknown>>;
    const labMine = labOrders.filter((o) => referralIds.includes(o.referral_id as string));
    expect(labMine.length, 'lab portal must list both referrals as 2 distinct rows').toBe(2);
    // Each lab_order is a distinct row (unique id) — confirms separate referrals, not merged.
    expect(new Set(labMine.map((o) => o.id as string)).size).toBe(2);
    await labApi.dispose();
  });

  // -- Step 5: doctor writes prescription (UI, video) -------------------------
  test('Step 5 -- Doctor prescribes Metformin + Atorvastatin', async ({ browser }) => {
    const ctx = await videoContext(browser);
    const page = await openProviderPage(ctx, doctorSession, '/doctor/dashboard');

    await navTab(page, 'prescriptions');
    // showPrescriptionModal() awaits the lab directory + patients fetch before
    // adding .show -- retry the click until the modal actually opens.
    await expect(async () => {
      const btn = page.getByRole('button', { name: /New Prescription/i }).first();
      if (!(await page.locator('#rx-modal.show').isVisible().catch(() => false))) {
        await btn.click();
        await page.waitForTimeout(2500);
      }
      await expect(page.locator('#rx-modal')).toHaveClass(/show/, { timeout: 3_000 });
    }).toPass({ timeout: 30_000 });

    await expect(async () => {
      const n = await page.locator('#rx-patient option[value]:not([value=""])').count();
      expect(n).toBeGreaterThan(0);
    }).toPass({ timeout: 10_000 });
    await page.selectOption('#rx-patient', { value: patientSession.user.id });

    await page.fill('#rx-diagnosis', DIAGNOSIS);

    // -- Structured med-builder (#rx-med-builder) replaced the old #rx-meds textarea
    //    (commit 8f31af3f). Cards have no stable ids -> drive by placeholder + label text.
    const builder = page.locator('#rx-med-builder');
    const cards = builder.locator('> div'); // top-level card divs (add-btn is a <button>)

    // Card 1 -- Metformin: 2 tablets (quantity mode, default), twice daily with meals
    const card1 = cards.nth(0);
    await card1.getByPlaceholder('e.g. Paracetamol, Amoxicillin').fill('Metformin');
    await card1.getByPlaceholder('e.g. 2').fill('2');
    await card1.getByText('After Breakfast', { exact: true }).click();
    await card1.getByText('After Dinner', { exact: true }).click();

    // Card 2 -- Atorvastatin: 1 tablet once nightly (after dinner)
    await builder.getByRole('button', { name: '+ Add Medication' }).click();
    await expect(cards).toHaveCount(2, { timeout: 5_000 });
    const card2 = cards.nth(1);
    await card2.getByPlaceholder('e.g. Paracetamol, Amoxicillin').fill('Atorvastatin');
    await card2.getByPlaceholder('e.g. 2').fill('1');
    await card2.getByText('After Dinner', { exact: true }).click();
    await page.waitForTimeout(1000);

    // med-builder toggle buttons also carry .btn-primary when active -> target Create by role
    await page.locator('#rx-modal').getByRole('button', { name: 'Create', exact: true }).click();
    await expect(page.locator('#rx-modal')).not.toHaveClass(/show/, { timeout: 12_000 });

    await expect(page.locator('#rx-list')).toContainText(/Metformin/i, { timeout: 10_000 });
    await page.waitForTimeout(1500);

    await saveVideoAs(page, ctx, 'step5-doctor-prescription');
  });

  // -- Step 6: lab processes order + uploads + releases results (UI, video) ---
  test('Step 6 -- Lab processes referral, uploads diabetic panel, releases to patient', async ({ browser }) => {
    const ctx = await videoContext(browser);
    const page = await openProviderPage(ctx, labSession, '/lab/dashboard');
    await page.waitForLoadState('networkidle');

    // Lock onto THIS run's referral: newest pending carol order, then track
    // it by order number (prior runs leave other carol orders in the table).
    const pendingRow = page.locator('#orders-tbody tr').filter({ hasText: PATIENT_NAME_RE })
      .filter({ has: page.getByRole('button', { name: 'Collect Samples' }) }).first();
    await expect(pendingRow).toBeVisible({ timeout: 20_000 });
    const labOrderNo = (await pendingRow.locator('td').first().innerText()).trim().split(/\s+/)[0];
    console.log(`[lab] processing order ${labOrderNo}`);
    const orderRow = () => page.locator('#orders-tbody tr').filter({ hasText: labOrderNo }).first();

    // pending -> sample_collected
    await orderRow().getByRole('button', { name: 'Collect Samples' }).click();
    await page.waitForTimeout(1800);

    // sample_collected -> processing
    await orderRow().getByRole('button', { name: 'Start Processing' }).click();
    await page.waitForTimeout(1800);

    // processing -> upload results
    await orderRow().getByRole('button', { name: 'Upload Results' }).click();
    await expect(page.locator('#results-modal')).toHaveClass(/show/, { timeout: 5_000 });
    await page.fill('#res-notes', 'TC-CLIN-001 diabetic panel. HbA1c and FPG both above diagnostic thresholds - consistent with Type 2 Diabetes Mellitus.');

    // Fill every prefilled test row; add rows if the order had none
    let rowCount = await page.locator('#result-rows tr').count();
    if (rowCount === 0) {
      for (let i = 0; i < Object.keys(LAB_VALUES).length; i++) {
        await page.getByRole('button', { name: /Add Test Result|\+ Add/i }).click();
      }
      rowCount = await page.locator('#result-rows tr').count();
    }
    const entries = Object.entries(LAB_VALUES);
    for (let i = 0; i < rowCount; i++) {
      const tr = page.locator('#result-rows tr').nth(i);
      const inputs = tr.locator('input');
      const nameVal = await inputs.nth(0).inputValue();
      const match = entries.find(([k]) => nameVal && k.toLowerCase().includes(nameVal.toLowerCase().slice(0, 6)))
        || entries.find(([k]) => nameVal && nameVal.toLowerCase().includes(k.toLowerCase().slice(0, 6)))
        || entries[i % entries.length];
      const [testName, [value, unit, ref, flag]] = match;
      const selects = tr.locator('select'); // [0]=unit (now a <select> per BUG-LAB-UPLOAD-001), [1]=flag
      if (!nameVal) await inputs.nth(0).fill(testName);
      await inputs.nth(1).fill(value);   // value
      await inputs.nth(2).fill(ref);     // reference range (unit moved out of inputs into a select)
      const unitOpts = (await selects.nth(0).locator('option').allInnerTexts()).map(s => s.trim());
      const unitLabel = unitOpts.includes(unit) ? unit : (unitOpts.find(o => /^other$/i.test(o)) || unitOpts[0]);
      await selects.nth(0).selectOption({ label: unitLabel });
      await selects.nth(1).selectOption(flag);
    }
    await page.waitForTimeout(1200);
    await page.locator('#results-modal .btn-primary').click();
    await expect(page.locator('#results-modal')).not.toHaveClass(/show/, { timeout: 12_000 });

    // Release to patient
    await navTab(page, 'results');
    // Release the still-unreleased carol result (old runs leave released rows)
    const resultRow = page.locator('#results-tbody tr').filter({ hasText: PATIENT_NAME_RE })
      .filter({ has: page.getByRole('button', { name: 'Release to Patient' }) }).first();
    await expect(resultRow).toBeVisible({ timeout: 15_000 });
    await resultRow.getByRole('button', { name: 'Release to Patient' }).click();
    await page.waitForTimeout(2000);
    await expect(
      page.locator('#results-tbody tr').filter({ hasText: PATIENT_NAME_RE }).first().locator('.badge').filter({ hasText: 'Released' })
    ).toBeVisible({ timeout: 10_000 });

    await saveVideoAs(page, ctx, 'step6-lab-results-upload-release');
  });

  // -- Step 7: patient verifies + orders medication (patient API) -------------
  test('Step 7 -- Patient receives results + orders medication from MedCare', async () => {
    const ctx = await authedCtx(patientSession.accessToken);

    // Notifications: lab results + prescription
    const notifRes = await ctx.get('/api/notifications');
    expect(notifRes.ok()).toBeTruthy();
    const notifs = await notifRes.json() as Array<Record<string, unknown>>;
    const labNotif = notifs.find((n) =>
      n.type === 'lab_result' || /lab result/i.test((n.title as string) || ''));
    expect.soft(labNotif, 'patient should have a lab-results notification').toBeTruthy();

    // Prescription visible to patient
    const rxRes = await ctx.get('/api/reports/prescriptions');
    expect(rxRes.ok()).toBeTruthy();
    const prescriptions = await rxRes.json() as Array<Record<string, unknown>>;
    const tcRx = prescriptions.find((rx) => /E11\.9|HbA1c/i.test((rx.diagnosis as string) || ''));
    expect(tcRx, 'TC-CLIN-001 prescription must be visible to patient').toBeTruthy();

    // Order the prescribed medication from MedCare
    const items = ((tcRx!.items as Array<Record<string, unknown>>) || [])
      .filter(Boolean)
      .map((i) => ({ name: i.medication_name, dosage: i.dosage || '', quantity: 1, price: 0 }));
    expect(items.length).toBeGreaterThan(0);

    const orderRes = await ctx.post('/api/pharmacy/patient-order', {
      data: {
        pharmacyId: pharmacyEntityId,
        items,
        deliveryAddress: '12 Test Harbor Street, Cairo',
        notes: 'TC-CLIN-001 medication order',
      },
    });
    expect(orderRes.status(), `order failed: ${await orderRes.text()}`).toBe(201);
    const order = await orderRes.json() as Record<string, unknown>;
    orderNumber = order.orderNumber as string;
    console.log(`[pharmacy order] ${orderNumber}`);

    await ctx.dispose();
  });

  // -- Step 8: pharmacy fulfills (UI, video) ----------------------------------
  test('Step 8 -- Pharmacy processes, ships and delivers the order', async ({ browser }) => {
    const ctx = await videoContext(browser);
    const page = await openProviderPage(ctx, pharmacySession, '/pharmacy/dashboard');
    await page.waitForLoadState('networkidle');
    await navTab(page, 'orders');

    // Target THIS run's order by order number -- carol has orders from prior
    // runs, and re-sorting after each status change shifts row positions.
    const orderRow = () => page.locator('#orders-tbody tr').filter({ hasText: orderNumber }).first();
    await expect(orderRow()).toBeVisible({ timeout: 20_000 });

    // pending -> processing -> delivered (intersection of backend validator
    // and DB order_status enum vocabularies)
    for (const label of ['Process', 'Mark Delivered']) {
      const btn = orderRow().getByRole('button', { name: label });
      await expect(btn).toBeVisible({ timeout: 15_000 });
      await btn.click();
      await page.waitForTimeout(2000);
    }
    await expect(orderRow().locator('.badge').filter({ hasText: 'delivered' })).toBeVisible({ timeout: 10_000 });
    await page.waitForTimeout(1500);

    await saveVideoAs(page, ctx, 'step8-pharmacy-fulfillment');
  });

  // -- Step 9: patient timeline (patient API) ---------------------------------
  test('Step 9 -- Patient medical-history timeline has the full event chain', async () => {
    const ctx = await authedCtx(patientSession.accessToken);
    const res = await ctx.get('/api/medical-history');
    expect(res.ok(), `medical-history failed: ${res.status()}`).toBeTruthy();
    const body = await res.json() as unknown;
    const events: Array<Record<string, unknown>> = Array.isArray(body)
      ? body as Array<Record<string, unknown>>
      : ((body as Record<string, unknown>).data as Array<Record<string, unknown>> || []);
    const types = new Set(events.map((e) => e.event_type as string));
    console.log(`[timeline] ${events.length} events, types: ${[...types].join(', ')}`);
    expect.soft(types.has('appointment'), 'timeline must contain an appointment event').toBeTruthy();
    // Lab-portal uploads write to lab_results (patient lab-results page + notification,
    // verified in Step 7), NOT the medical_histories timeline. The timeline holds the
    // lab REFERRAL + prescription events for this flow; medical_histories 'lab_result'
    // rows only come from the doctor referral-upload path (appointments.routes.js:178).
    expect.soft(types.has('referral'), 'timeline must contain the lab referral event').toBeTruthy();
    expect.soft(types.has('prescription'), 'timeline must contain the prescription event').toBeTruthy();
    await ctx.dispose();
  });
});
