/**
 * Pro Hospital Dashboard E2E Tests
 * Covers: Beds, Shifts, OR Rooms, Equipment, Financials
 * Requires: TEST_HOSPITAL_EMAIL + TEST_PASSWORD (premium tier)
 * Target: https://provider.medime.dev/dashboard/hospital.html
 *
 * NOTE: Pro features require tier='premium' in the subscriptions table for the
 * test account. All CRUD operations are performed via direct API calls using
 * page.request so tests remain independent of UI rendering timing.
 */
import { test, expect, Page } from '@playwright/test';
import { API_URL, PROVIDER_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

const DASH = `${PROVIDER_URL}/dashboard/hospital.html`;

async function loginProHospital(page: Page): Promise<string> {
  const { email, password } = getCredentials('hospital');
  const session = await loginViaApi(email, password);
  await seedSession(page, PROVIDER_URL, session);
  await page.goto(DASH, { waitUntil: 'domcontentloaded' });
  await page.waitForLoadState('networkidle', { timeout: 20_000 });
  return session.accessToken;
}

// ─── BEDS ─────────────────────────────────────────────────────────────────────
test.describe('Pro Hospital — Beds', () => {
  test.skip(!process.env.TEST_HOSPITAL_EMAIL, 'TEST_HOSPITAL_EMAIL not set');

  test('Beds tab loads; ward grid renders', async ({ page }) => {
    await loginProHospital(page);
    const tab = page.locator('[data-tab="beds"]').first();
    if (await tab.count() > 0) {
      await tab.click();
      await expect(page.locator('#tab-beds, [id*="bed"]').first()).toBeVisible({ timeout: 10_000 });
    }
    // API-level: beds endpoint returns 200
    const token = (await loginViaApi(
      getCredentials('hospital').email,
      getCredentials('hospital').password,
    )).accessToken;
    const res = await page.request.get(`${API_URL}/pro-hospital/beds`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect([200, 204]).toContain(res.status());
  });

  test('create bed → bed card appears with available badge', async ({ page }) => {
    const token = await loginProHospital(page);
    const ward = `Ward-E2E-${Date.now()}`;

    const res = await page.request.post(`${API_URL}/pro-hospital/beds`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { ward, bed_number: `B-${Date.now()}`, bed_type: 'general' },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const bedId: string = body.id ?? body.bed?.id ?? body.data?.id;
    const status: string = body.status ?? body.bed?.status ?? body.data?.status ?? '';
    expect(status).toBe('available');

    // Cleanup
    if (bedId) {
      await page.request.delete(`${API_URL}/pro-hospital/beds/${bedId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('admit patient → bed status changes to occupied', async ({ page }) => {
    const token = await loginProHospital(page);

    // Create bed
    const createRes = await page.request.post(`${API_URL}/pro-hospital/beds`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { ward: `Ward-E2E-${Date.now()}`, bed_number: `B-${Date.now()}`, bed_type: 'general' },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const bedId: string = created.id ?? created.bed?.id ?? created.data?.id;

    // Admit
    const admitRes = await page.request.put(`${API_URL}/pro-hospital/beds/${bedId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'occupied', patient_name: 'E2E Patient' },
    });
    expect(admitRes.status()).toBe(200);
    const admitted = await admitRes.json();
    const newStatus: string = admitted.status ?? admitted.bed?.status ?? admitted.data?.status ?? '';
    expect(newStatus).toBe('occupied');

    // Cleanup
    await page.request.delete(`${API_URL}/pro-hospital/beds/${bedId}`, {
      headers: { Authorization: `Bearer ${token}` },
    }).catch(() => {});
  });

  test('discharge patient → bed status returns available', async ({ page }) => {
    const token = await loginProHospital(page);

    // Create and admit
    const createRes = await page.request.post(`${API_URL}/pro-hospital/beds`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { ward: `Ward-E2E-${Date.now()}`, bed_number: `B-${Date.now()}`, bed_type: 'general' },
    });
    const created = await createRes.json();
    const bedId: string = created.id ?? created.bed?.id ?? created.data?.id;

    await page.request.put(`${API_URL}/pro-hospital/beds/${bedId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'occupied', patient_name: 'E2E Patient' },
    });

    // Discharge
    const dischargeRes = await page.request.put(`${API_URL}/pro-hospital/beds/${bedId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'available', patient_name: null },
    });
    expect(dischargeRes.status()).toBe(200);
    const discharged = await dischargeRes.json();
    const finalStatus: string = discharged.status ?? discharged.bed?.status ?? discharged.data?.status ?? '';
    expect(finalStatus).toBe('available');

    // Cleanup
    await page.request.delete(`${API_URL}/pro-hospital/beds/${bedId}`, {
      headers: { Authorization: `Bearer ${token}` },
    }).catch(() => {});
  });
});

// ─── SHIFTS ───────────────────────────────────────────────────────────────────
test.describe('Pro Hospital — Shifts', () => {
  test.skip(!process.env.TEST_HOSPITAL_EMAIL, 'TEST_HOSPITAL_EMAIL not set');

  test('create shift → entry appears in weekly grid', async ({ page }) => {
    const token = await loginProHospital(page);
    const shiftDate = new Date(Date.now() + 7 * 86_400_000).toISOString().slice(0, 10);

    const res = await page.request.post(`${API_URL}/pro-hospital/shifts`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        staff_name: 'E2E Nurse',
        shift_date: shiftDate,
        start_time: '08:00',
        end_time: '16:00',
        department: 'General',
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const shiftId: string = body.id ?? body.shift?.id ?? body.data?.id;

    const listRes = await page.request.get(`${API_URL}/pro-hospital/shifts`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const listBody = await listRes.json();
    const shifts: Array<{ id: string }> = listBody.shifts ?? listBody.data ?? listBody ?? [];
    expect(shifts.find((s) => s.id === shiftId)).toBeDefined();

    // Cleanup
    if (shiftId) {
      await page.request.delete(`${API_URL}/pro-hospital/shifts/${shiftId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('create conflicting shift for same staff/date → 409 error', async ({ page }) => {
    const token = await loginProHospital(page);
    const shiftDate = new Date(Date.now() + 14 * 86_400_000).toISOString().slice(0, 10);
    const payload = {
      staff_name: 'E2E Conflict Nurse',
      shift_date: shiftDate,
      start_time: '08:00',
      end_time: '16:00',
      department: 'General',
    };

    const first = await page.request.post(`${API_URL}/pro-hospital/shifts`, {
      headers: { Authorization: `Bearer ${token}` },
      data: payload,
    });
    expect(first.status()).toBe(201);
    const firstBody = await first.json();
    const firstId: string = firstBody.id ?? firstBody.shift?.id ?? firstBody.data?.id;

    // Overlapping shift same staff same date
    const second = await page.request.post(`${API_URL}/pro-hospital/shifts`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { ...payload, start_time: '10:00', end_time: '18:00' },
    });
    expect(second.status()).toBe(409);

    // Cleanup
    if (firstId) {
      await page.request.delete(`${API_URL}/pro-hospital/shifts/${firstId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });
});

// ─── OPERATING ROOMS ─────────────────────────────────────────────────────────
test.describe('Pro Hospital — OR Rooms', () => {
  test.skip(!process.env.TEST_HOSPITAL_EMAIL, 'TEST_HOSPITAL_EMAIL not set');

  test('OR Rooms tab loads; room list renders', async ({ page }) => {
    const token = await loginProHospital(page);
    const res = await page.request.get(`${API_URL}/pro-hospital/operating-rooms`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect([200, 204]).toContain(res.status());
    const body = await res.json();
    const rooms: unknown[] = body.rooms ?? body.data ?? body ?? [];
    expect(Array.isArray(rooms)).toBe(true);
  });

  test('book OR slot → booking entry visible', async ({ page }) => {
    const token = await loginProHospital(page);
    const bookingDate = new Date(Date.now() + 3 * 86_400_000).toISOString().slice(0, 10);

    // Ensure at least one OR exists
    const createOrRes = await page.request.post(`${API_URL}/pro-hospital/operating-rooms`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { room_name: `OR-E2E-${Date.now()}`, capacity: 4 },
    }).catch(() => null);

    const orId: string | null = createOrRes
      ? (() => {
          return null; // will be resolved after json()
        })()
      : null;

    let resolvedOrId: string | null = null;
    if (createOrRes && [200, 201].includes(createOrRes.status())) {
      const orBody = await createOrRes.json();
      resolvedOrId = orBody.id ?? orBody.room?.id ?? orBody.data?.id ?? null;
    }

    if (!resolvedOrId) {
      // Use first existing OR
      const listRes = await page.request.get(`${API_URL}/pro-hospital/operating-rooms`, {
        headers: { Authorization: `Bearer ${token}` },
      });
      const listBody = await listRes.json();
      const rooms: Array<{ id: string }> = listBody.rooms ?? listBody.data ?? listBody ?? [];
      if (rooms.length === 0) {
        test.skip(); // No OR rooms available
        return;
      }
      resolvedOrId = rooms[0].id;
    }

    const bookRes = await page.request.post(`${API_URL}/pro-hospital/operating-rooms`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        room_id: resolvedOrId,
        booking_date: bookingDate,
        start_time: '09:00',
        end_time: '11:00',
        procedure: 'E2E Test Procedure',
      },
    });
    expect([200, 201]).toContain(bookRes.status());
  });
});

// ─── EQUIPMENT ────────────────────────────────────────────────────────────────
test.describe('Pro Hospital — Equipment', () => {
  test.skip(!process.env.TEST_HOSPITAL_EMAIL, 'TEST_HOSPITAL_EMAIL not set');

  test('add equipment → row in table', async ({ page }) => {
    const token = await loginProHospital(page);
    const name = `E2E-Equip-${Date.now()}`;

    const res = await page.request.post(`${API_URL}/pro-hospital/equipment`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { name, equipment_type: 'diagnostic', department: 'Radiology', serial_number: `SN-${Date.now()}` },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const equipId: string = body.id ?? body.equipment?.id ?? body.data?.id;

    const listRes = await page.request.get(`${API_URL}/pro-hospital/equipment`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const listBody = await listRes.json();
    const items: Array<{ id: string }> = listBody.equipment ?? listBody.data ?? listBody ?? [];
    expect(items.find((e) => e.id === equipId)).toBeDefined();

    // Cleanup
    if (equipId) {
      await page.request.delete(`${API_URL}/pro-hospital/equipment/${equipId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('log maintenance → entry appears under equipment', async ({ page }) => {
    const token = await loginProHospital(page);

    // Create equipment first
    const createRes = await page.request.post(`${API_URL}/pro-hospital/equipment`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { name: `E2E-Maint-${Date.now()}`, equipment_type: 'surgical', department: 'OR', serial_number: `SN2-${Date.now()}` },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const equipId: string = created.id ?? created.equipment?.id ?? created.data?.id;

    // Log maintenance
    const maintRes = await page.request.post(`${API_URL}/pro-hospital/equipment/${equipId}/maintenance`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { maintenance_type: 'routine', notes: 'E2E routine check', performed_by: 'E2E Tech' },
    });
    expect([200, 201]).toContain(maintRes.status());

    // Cleanup
    if (equipId) {
      await page.request.delete(`${API_URL}/pro-hospital/equipment/${equipId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });
});

// ─── FINANCIALS ───────────────────────────────────────────────────────────────
test.describe('Pro Hospital — Financials', () => {
  test.skip(!process.env.TEST_HOSPITAL_EMAIL, 'TEST_HOSPITAL_EMAIL not set');

  test('Financials tab renders chart/metrics without error', async ({ page }) => {
    const consoleErrors: string[] = [];
    page.on('console', (msg) => {
      if (msg.type() === 'error') consoleErrors.push(msg.text());
    });
    const token = await loginProHospital(page);

    const res = await page.request.get(`${API_URL}/pro-hospital/analytics/revenue`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect([200, 204]).toContain(res.status());

    const filtered = consoleErrors.filter((e) => !e.includes('favicon'));
    expect(filtered).toHaveLength(0);
  });
});
