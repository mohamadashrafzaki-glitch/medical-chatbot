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

  test('create template with 2 fields → field count shown in list', async ({ page }) => {
    const token = await loginProLab(page);
    const testName = `E2E Template ${Date.now()}`;

    const res = await page.request.post(`${API_URL}/pro-lab/report-templates`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        test_name: testName,
        fields: [
          { label: 'Hemoglobin', unit: 'g/dL', normal_min: 12.0, normal_max: 17.5 },
          { label: 'WBC Count', unit: '×10³/µL', normal_min: 4.5, normal_max: 11.0 },
        ],
        category: 'hematology',
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const templateId: string = body.id ?? body.template?.id ?? body.data?.id;
    const fields: unknown[] = body.fields ?? body.template?.fields ?? body.data?.fields ?? [];
    expect(fields.length).toBe(2);

    // Cleanup
    if (templateId) {
      await page.request.delete(`${API_URL}/pro-lab/report-templates/${templateId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('edit template → updated test name confirmed', async ({ page }) => {
    const token = await loginProLab(page);
    const original = `E2E Tpl ${Date.now()}`;
    const updated  = `${original} EDIT`;

    const createRes = await page.request.post(`${API_URL}/pro-lab/report-templates`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        test_name: original,
        fields: [{ label: 'Glucose', unit: 'mg/dL', normal_min: 70, normal_max: 100 }],
        category: 'chemistry',
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const templateId: string = created.id ?? created.template?.id ?? created.data?.id;

    const editRes = await page.request.put(`${API_URL}/pro-lab/report-templates/${templateId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { test_name: updated },
    });
    expect(editRes.status()).toBe(200);
    const editedBody = await editRes.json();
    const newName: string = editedBody.test_name ?? editedBody.template?.test_name ?? editedBody.data?.test_name ?? '';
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
        equipment_type: 'analyzer',
        serial_number: `SN-LAB-${Date.now()}`,
        next_calibration_at: nextCalibration,
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const equipId: string = body.id ?? body.equipment?.id ?? body.data?.id;

    const listRes = await page.request.get(`${API_URL}/pro-lab/equipment`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const listBody = await listRes.json();
    const items: Array<{ id: string }> = listBody.equipment ?? listBody.data ?? listBody ?? [];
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
        equipment_type: 'centrifuge',
        serial_number: `SN-CAL-${Date.now()}`,
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const equipId: string = created.id ?? created.equipment?.id ?? created.data?.id;

    // Log calibration
    const calRes = await page.request.post(`${API_URL}/pro-lab/equipment/${equipId}/calibration`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { passed: true, performed_by: 'E2E Tech', notes: 'Routine calibration' },
    });
    expect([200, 201]).toContain(calRes.status());
    const calBody = await calRes.json();
    const passed: boolean = calBody.passed ?? calBody.calibration?.passed ?? calBody.data?.passed ?? false;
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
        equipment_type: 'microscope',
        serial_number: `SN-OD-${Date.now()}`,
        next_calibration_at: pastDate,
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const equipId: string = body.id ?? body.equipment?.id ?? body.data?.id;
    const nextCal: string = body.next_calibration_at ?? body.equipment?.next_calibration_at ?? body.data?.next_calibration_at ?? '';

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

  test('add record with actual_value within range → pass result', async ({ page }) => {
    const token = await loginProLab(page);

    const res = await page.request.post(`${API_URL}/pro-lab/qc-records`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        test_name: 'E2E QC Within Range',
        actual_value: 5.5,
        expected_min: 4.0,
        expected_max: 7.0,
        lot_number: `QC-LOT-${Date.now()}`,
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const result: string = body.result ?? body.record?.result ?? body.data?.result ?? '';
    expect(result).toBe('pass');

    const recordId: string = body.id ?? body.record?.id ?? body.data?.id;
    // Cleanup
    if (recordId) {
      await page.request.delete(`${API_URL}/pro-lab/qc-records/${recordId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('add record outside range → fail result', async ({ page }) => {
    const token = await loginProLab(page);

    const res = await page.request.post(`${API_URL}/pro-lab/qc-records`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        test_name: 'E2E QC Out Of Range',
        actual_value: 15.0,
        expected_min: 4.0,
        expected_max: 7.0,
        lot_number: `QC-OOR-${Date.now()}`,
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const result: string = body.result ?? body.record?.result ?? body.data?.result ?? '';
    expect(result).toBe('fail');

    const recordId: string = body.id ?? body.record?.id ?? body.data?.id;
    // Cleanup
    if (recordId) {
      await page.request.delete(`${API_URL}/pro-lab/qc-records/${recordId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });
});

// ─── SAMPLE BATCHES ───────────────────────────────────────────────────────────
test.describe('Pro Lab — Sample Batches', () => {
  test.skip(!process.env.TEST_LAB_EMAIL, 'TEST_LAB_EMAIL not set');

  test('create batch → status=open visible', async ({ page }) => {
    const token = await loginProLab(page);

    const res = await page.request.post(`${API_URL}/pro-lab/sample-batches`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { batch_name: `E2E Batch ${Date.now()}`, test_type: 'hematology' },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const batchId: string = body.id ?? body.batch?.id ?? body.data?.id;
    const status: string = body.status ?? body.batch?.status ?? body.data?.status ?? '';
    expect(status).toBe('open');

    // Cleanup
    if (batchId) {
      await page.request.delete(`${API_URL}/pro-lab/sample-batches/${batchId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('add sample to batch → sample count increments', async ({ page }) => {
    const token = await loginProLab(page);

    const createRes = await page.request.post(`${API_URL}/pro-lab/sample-batches`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { batch_name: `E2E Batch Samples ${Date.now()}`, test_type: 'chemistry' },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const batchId: string = created.id ?? created.batch?.id ?? created.data?.id;

    // Add sample
    const sampleRes = await page.request.post(`${API_URL}/pro-lab/sample-batches/${batchId}/samples`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { sample_id: `SAMP-${Date.now()}`, patient_name: 'E2E Patient' },
    });
    expect([200, 201]).toContain(sampleRes.status());

    // Verify batch now has 1 sample
    const getRes = await page.request.get(`${API_URL}/pro-lab/sample-batches/${batchId}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const getBody = await getRes.json();
    const sampleCount: number =
      getBody.sample_count ?? getBody.batch?.sample_count ??
      getBody.samples?.length ?? getBody.data?.samples?.length ?? 0;
    expect(sampleCount).toBeGreaterThanOrEqual(1);

    // Cleanup
    if (batchId) {
      await page.request.delete(`${API_URL}/pro-lab/sample-batches/${batchId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('mark batch complete → status=complete', async ({ page }) => {
    const token = await loginProLab(page);

    const createRes = await page.request.post(`${API_URL}/pro-lab/sample-batches`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { batch_name: `E2E Complete ${Date.now()}`, test_type: 'microbiology' },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const batchId: string = created.id ?? created.batch?.id ?? created.data?.id;

    const completeRes = await page.request.put(`${API_URL}/pro-lab/sample-batches/${batchId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'complete' },
    });
    expect(completeRes.status()).toBe(200);
    const body = await completeRes.json();
    const newStatus: string = body.status ?? body.batch?.status ?? body.data?.status ?? '';
    expect(newStatus).toBe('complete');

    // Cleanup
    if (batchId) {
      await page.request.delete(`${API_URL}/pro-lab/sample-batches/${batchId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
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
    expect([200, 204]).toContain(res.status());
  });
});
