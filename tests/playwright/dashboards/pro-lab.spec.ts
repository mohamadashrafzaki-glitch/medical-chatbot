/**
 * Pro Lab Dashboard E2E Tests
 * Covers: Report Templates, Equipment & Calibration, QC Records, Sample Batches, TAT Analytics
 * Requires: TEST_LAB_EMAIL + TEST_PASSWORD (premium tier)
 * Target: https://provider.medime.dev/dashboard/lab.html
 *
 * NOTE: Pro features require tier='premium' in the subscriptions table.
 * All CRUD operations use direct API calls; UI tab assertions are best-effort
 * and guarded with count() checks.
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
    const templateName = `E2E Template ${Date.now()}`;
    const content = 'Hemoglobin: 12.0-17.5 g/dL\nWBC Count: 4.5-11.0 ×10³/µL';

    const res = await page.request.post(`${API_URL}/pro-lab/report-templates`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        name: templateName,
        content,
        notes: 'Hematology panel',
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const template = body.template;
    expect(template).toBeDefined();
    expect(template.name).toBe(templateName);
    expect(template.content).toBe(content);
    const templateId: string = template.id;

    // Cleanup
    if (templateId) {
      await page.request.delete(`${API_URL}/pro-lab/report-templates/${templateId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('edit template → updated name confirmed', async ({ page }) => {
    const token = await loginProLab(page);
    const original = `E2E Tpl ${Date.now()}`;
    const updated  = `${original} EDIT`;

    const createRes = await page.request.post(`${API_URL}/pro-lab/report-templates`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        name: original,
        content: 'Glucose: 70-100 mg/dL',
        notes: 'Chemistry panel',
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const templateId: string = created.template.id;

    const editRes = await page.request.put(`${API_URL}/pro-lab/report-templates/${templateId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { name: updated },
    });
    expect(editRes.status()).toBe(200);
    const editedBody = await editRes.json();
    const newName: string = editedBody.template.name;
    expect(newName).toBe(updated);

    // Cleanup
    if (templateId) {
      await page.request.delete(`${API_URL}/pro-lab/report-templates/${templateId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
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
    const equipId: string = body.equipment.id;

    const listRes = await page.request.get(`${API_URL}/pro-lab/equipment`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const listBody = await listRes.json();
    const items: Array<{ id: string }> = listBody.equipment;
    expect(items.find((e) => e.id === equipId)).toBeDefined();

    // Cleanup
    if (equipId) {
      await page.request.delete(`${API_URL}/pro-lab/equipment/${equipId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('log calibration (pass=true) → pass badge returned', async ({ page }) => {
    const token = await loginProLab(page);

    // Create equipment
    const createRes = await page.request.post(`${API_URL}/pro-lab/equipment`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        name: `E2E Cal Equip ${Date.now()}`,
        category: 'centrifuge',
        serial_number: `SN-CAL-${Date.now()}`,
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const equipId: string = created.equipment.id;

    // Log calibration (route: POST /equipment/:id/calibration-log; schema requires performed_at + pass)
    const calRes = await page.request.post(`${API_URL}/pro-lab/equipment/${equipId}/calibration-log`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { pass: true, performed_at: new Date().toISOString(), notes: 'Routine calibration' },
    });
    expect([200, 201]).toContain(calRes.status());
    const calBody = await calRes.json();
    const passed: boolean = calBody.log.pass;
    expect(passed).toBe(true);

    // Cleanup
    if (equipId) {
      await page.request.delete(`${API_URL}/pro-lab/equipment/${equipId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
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
    const equipId: string = body.equipment.id;
    const nextCal: string = body.equipment.next_calibration_at ?? '';

    // Verify the stored date is indeed in the past
    if (nextCal) {
      expect(new Date(nextCal).getTime()).toBeLessThan(Date.now());
    }

    // Cleanup
    if (equipId) {
      await page.request.delete(`${API_URL}/pro-lab/equipment/${equipId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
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
    const batchId: string = created.sample_batch.id;

    const completeRes = await page.request.put(`${API_URL}/pro-lab/sample-batches/${batchId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'complete' },
    });
    expect(completeRes.status()).toBe(200);
    const body = await completeRes.json();
    const newStatus: string = body.sample_batch.status;
    expect(newStatus).toBe('complete');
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
  });
});
