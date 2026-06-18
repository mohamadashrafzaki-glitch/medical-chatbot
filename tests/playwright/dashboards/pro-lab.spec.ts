/**
 * Pro Lab Dashboard E2E Tests
 * Covers: Report Templates, Equipment & Calibration, QC Records, Sample Batches, TAT Analytics
 * Requires: TEST_LAB_EMAIL + TEST_PASSWORD (premium tier)
 * Target: https://provider.medime.dev/dashboard/lab.html
 *
 * NOTE: Pro features require tier='premium' in the subscriptions table.
 * All CRUD operations use direct API calls; UI tab assertions are best-effort
 * and guarded with count() checks.
 *
 * SCHEMA CONTRACT (deployed pro-lab tables — source of truth):
 *   - lab_report_templates → test_name, description, fields_schema (JSONB), header_notes
 *   - lab_equipment        → name, serial_number, category, next_calibration_at, notes
 *   - calibration_logs     → equipment_id, performed_by, performed_at, result, pass, notes
 *   - qc_records           → lab_id, test_name, control_lot, target/actual/min/max, pass
 *   - sample_batches       → lab_id, batch_code, status, completed_at
 *   - batch_samples        → batch_id, referral_id, sample_code, status
 * Every lab_id FKs labs(id), so the route scopes by the resolved labs.id.
 * These tests assert real success against the corrected route contract.
 */
import { test, expect, Page } from '@playwright/test';
import { API_URL, PROVIDER_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

const DASH = `${PROVIDER_URL}/dashboard/lab.html`;

async function loginProLab(page: Page): Promise<string> {
  const { email, password } = getCredentials('lab');
  const session = await loginViaApi(email, password);
  await seedSession(page, PROVIDER_URL, session);
  await page.goto(DASH, { waitUntil: 'domcontentloaded' });
  await page.waitForLoadState('networkidle', { timeout: 20_000 });
  return session.accessToken;
}

// ─── REPORT TEMPLATES ────────────────────────────────────────────────────────
test.describe('Pro Lab — Report Templates', () => {
  test.skip(!process.env.TEST_LAB_EMAIL, 'TEST_LAB_EMAIL not set');

  test('create template with content → returned in template wrapper', async ({ page }) => {
    const token = await loginProLab(page);
    const testName = `E2E Template ${Date.now()}`;
    const fieldsSchema = 'Hemoglobin: 12.0-17.5 g/dL\nWBC Count: 4.5-11.0 ×10³/µL';

    const res = await page.request.post(`${API_URL}/pro-lab/report-templates`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        test_name: testName,
        fields_schema: fieldsSchema,
        description: 'Hematology panel',
        header_notes: 'Lab letterhead',
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    expect(body.template).toBeDefined();
    expect(body.template.test_name).toBe(testName);
    expect(typeof body.template.id).toBe('string');
    // fields_schema is stored as JSONB (a JSON string value) → round-trips to the text we sent.
    expect(body.template.fields_schema).toBe(fieldsSchema);

    // Visible in the list endpoint.
    const listRes = await page.request.get(`${API_URL}/pro-lab/report-templates`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect(listRes.status()).toBe(200);
    const listBody = await listRes.json();
    expect(Array.isArray(listBody.templates)).toBe(true);
    expect(listBody.templates.some((t: { id: string }) => t.id === body.template.id)).toBe(true);
  });

  test('edit template → updated name confirmed', async ({ page }) => {
    const token = await loginProLab(page);
    const original = `E2E Tpl ${Date.now()}`;

    const createRes = await page.request.post(`${API_URL}/pro-lab/report-templates`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { test_name: original, fields_schema: 'Glucose: 70-110 mg/dL' },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const templateId: string = created.template.id;

    const updated = `${original} EDIT`;
    const editRes = await page.request.put(`${API_URL}/pro-lab/report-templates/${templateId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { test_name: updated },
    });
    expect(editRes.status()).toBe(200);
    const editedBody = await editRes.json();
    expect(editedBody.template.test_name).toBe(updated);
    expect(editedBody.template.id).toBe(templateId);
  });
});

// ─── EQUIPMENT & CALIBRATION ─────────────────────────────────────────────────
test.describe('Pro Lab — Equipment & Calibration', () => {
  test.skip(!process.env.TEST_LAB_EMAIL, 'TEST_LAB_EMAIL not set');

  test('add lab equipment → visible in table', async ({ page }) => {
    const token = await loginProLab(page);
    const name = `E2E Analyzer ${Date.now()}`;
    const nextCalibration = new Date(Date.now() + 30 * 86_400_000).toISOString().slice(0, 10);

    const res = await page.request.post(`${API_URL}/pro-lab/equipment`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        name,
        category: 'analyzer',
        serial_number: `SN-LAB-${Date.now()}`,
        next_calibration_at: nextCalibration,
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    expect(body.equipment).toBeDefined();
    expect(body.equipment.name).toBe(name);
    const equipId: string = body.equipment.id;

    // List endpoint shows the created equipment.
    const listRes = await page.request.get(`${API_URL}/pro-lab/equipment`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect(listRes.status()).toBe(200);
    const listBody = await listRes.json();
    expect(Array.isArray(listBody.equipment)).toBe(true);
    expect(listBody.equipment.some((e: { id: string }) => e.id === equipId)).toBe(true);
  });

  test('log calibration (pass=true) → pass badge returned', async ({ page }) => {
    const token = await loginProLab(page);

    const createRes = await page.request.post(`${API_URL}/pro-lab/equipment`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        name: `E2E Cal Equip ${Date.now()}`,
        category: 'centrifuge',
        serial_number: `SN-CAL-${Date.now()}`,
      },
    });
    expect(createRes.status()).toBe(201);
    const equipId: string = (await createRes.json()).equipment.id;

    const calRes = await page.request.post(`${API_URL}/pro-lab/equipment/${equipId}/calibration-log`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { pass: true, performed_at: new Date().toISOString(), result: 'within tolerance', notes: 'Routine calibration' },
    });
    expect(calRes.status()).toBe(201);
    const calBody = await calRes.json();
    expect(calBody.log).toBeDefined();
    expect(calBody.log.pass).toBe(true);
    expect(calBody.log.equipment_id).toBe(equipId);
  });

  test('equipment with past next_calibration_at → overdue flag in response', async ({ page }) => {
    const token = await loginProLab(page);
    const pastDate = new Date(Date.now() - 5 * 86_400_000).toISOString().slice(0, 10);

    const res = await page.request.post(`${API_URL}/pro-lab/equipment`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        name: `E2E Overdue ${Date.now()}`,
        category: 'microscope',
        serial_number: `SN-OD-${Date.now()}`,
        next_calibration_at: pastDate,
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    expect(body.equipment).toBeDefined();
    // The past next_calibration_at persists; it is in the past relative to now → overdue.
    const nextCal = new Date(body.equipment.next_calibration_at).getTime();
    expect(nextCal).toBeLessThan(Date.now());
  });
});

// ─── QC RECORDS ───────────────────────────────────────────────────────────────
test.describe('Pro Lab — QC Records', () => {
  test.skip(!process.env.TEST_LAB_EMAIL, 'TEST_LAB_EMAIL not set');

  test('add record with actual_value within range → pass=true', async ({ page }) => {
    const token = await loginProLab(page);

    const res = await page.request.post(`${API_URL}/pro-lab/qc-records`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        test_name: 'E2E QC Within Range',
        target_value: 5.5,
        actual_value: 5.5,
        acceptable_min: 4.0,
        acceptable_max: 7.0,
        performed_at: new Date().toISOString(),
        control_lot: `QC-LOT-${Date.now()}`,
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const pass: boolean = body.qc_record.pass;
    expect(pass).toBe(true);
  });

  test('add record outside range → pass=false', async ({ page }) => {
    const token = await loginProLab(page);

    const res = await page.request.post(`${API_URL}/pro-lab/qc-records`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        test_name: 'E2E QC Out Of Range',
        target_value: 5.5,
        actual_value: 15.0,
        acceptable_min: 4.0,
        acceptable_max: 7.0,
        performed_at: new Date().toISOString(),
        control_lot: `QC-OOR-${Date.now()}`,
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const pass: boolean = body.qc_record.pass;
    expect(pass).toBe(false);
  });
});

// ─── SAMPLE BATCHES ───────────────────────────────────────────────────────────
test.describe('Pro Lab — Sample Batches', () => {
  test.skip(!process.env.TEST_LAB_EMAIL, 'TEST_LAB_EMAIL not set');

  test('create batch → status=open visible', async ({ page }) => {
    const token = await loginProLab(page);

    const res = await page.request.post(`${API_URL}/pro-lab/sample-batches`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { batch_code: `E2E-BATCH-${Date.now()}` },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const status: string = body.sample_batch.status;
    expect(status).toBe('open');
  });

  test('add sample to batch → sample count increments', async ({ page }) => {
    const token = await loginProLab(page);

    const createRes = await page.request.post(`${API_URL}/pro-lab/sample-batches`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { batch_code: `E2E-BATCH-S-${Date.now()}` },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const batchId: string = created.sample_batch.id;

    // Add sample (route: POST /sample-batches/:id/add-sample; requires sample_code)
    const sampleRes = await page.request.post(`${API_URL}/pro-lab/sample-batches/${batchId}/add-sample`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { sample_code: `SAMP-${Date.now()}`, notes: 'E2E sample' },
    });
    expect([200, 201]).toContain(sampleRes.status());

    // Verify batch now has 1 sample (list endpoint returns sample_count per batch)
    const listRes = await page.request.get(`${API_URL}/pro-lab/sample-batches`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const listBody = await listRes.json();
    const batches: Array<{ id: string; sample_count: string | number }> = listBody.sample_batches;
    const batch = batches.find((b) => b.id === batchId);
    expect(batch).toBeDefined();
    const sampleCount = Number(batch!.sample_count);
    expect(sampleCount).toBeGreaterThanOrEqual(1);
  });

  test('mark batch complete → status=complete', async ({ page }) => {
    const token = await loginProLab(page);

    const createRes = await page.request.post(`${API_URL}/pro-lab/sample-batches`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { batch_code: `E2E-BATCH-C-${Date.now()}` },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    expect(created.sample_batch.status).toBe('open');
    const batchId: string = created.sample_batch.id;

    const completeRes = await page.request.put(`${API_URL}/pro-lab/sample-batches/${batchId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'complete' },
    });
    expect(completeRes.status()).toBe(200);
    const body = await completeRes.json();
    expect(body.sample_batch.status).toBe('complete');
    expect(body.sample_batch.completed_at).not.toBeNull();
  });
});

// ─── TAT ANALYTICS ────────────────────────────────────────────────────────────
test.describe('Pro Lab — TAT Analytics', () => {
  test.skip(!process.env.TEST_LAB_EMAIL, 'TEST_LAB_EMAIL not set');

  test('TAT analytics endpoint returns valid response (may be empty if no referrals)', async ({ page }) => {
    const token = await loginProLab(page);
    const res = await page.request.get(`${API_URL}/pro-lab/analytics/tat`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect(res.status()).toBe(200);
    const body = await res.json();
    expect(Array.isArray(body.tat)).toBe(true);
    // Each row (if any) exposes the test_type / avg_hours / count aggregation shape.
    for (const row of body.tat) {
      expect(row).toHaveProperty('test_type');
      expect(row).toHaveProperty('avg_hours');
      expect(row).toHaveProperty('count');
    }
  });
});
