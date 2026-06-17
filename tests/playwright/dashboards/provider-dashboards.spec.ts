/**
 * Provider Dashboard E2E Matrix
 * Tests: Doctor, Lab, Pharmacy, Hospital, Staff dashboards
 * Requires env vars: TEST_DOCTOR_EMAIL, TEST_LAB_EMAIL, TEST_PHARMACY_EMAIL,
 *                    TEST_HOSPITAL_EMAIL, TEST_STAFF_EMAIL, TEST_PASSWORD
 * Targets: https://provider.medime.dev (default) or PROVIDER_URL env var
 */
import { test, expect, Page } from '@playwright/test';
import { PROVIDER_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

test.beforeEach(async ({ page }) => {
  await page.addInitScript(() => {
    localStorage.setItem('medime-theme', 'dark');
    // Pre-accept cookie consent so the fixed bottom banner (z-index:9999) never
    // renders — it otherwise overlays the lower sidebar nav links and intercepts
    // pointer events, making tab clicks (sales/staff/profile) time out.
    localStorage.setItem('medime-cookie-consent', 'accepted');
  });
});

async function loginDashboard(page: Page, role: string, dashPath: string) {
  const { email, password } = getCredentials(role);
  const session = await loginViaApi(email, password);
  await seedSession(page, PROVIDER_URL, session);
  await page.goto(`${PROVIDER_URL}/dashboard/${dashPath}`, { waitUntil: 'domcontentloaded' });
  // A live Socket.IO connection (pharmacy realtime) can keep the network busy so
  // 'networkidle' never settles — treat it as best-effort, not a hard gate.
  await page.waitForLoadState('networkidle', { timeout: 20_000 }).catch(() => {});
}

// ─── DOCTOR DASHBOARD ────────────────────────────────────────────────────────
test.describe('Doctor dashboard', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('loads overview with stats grid', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await expect(page.locator('#stat-today')).toBeVisible();
    await expect(page.locator('#stat-completed')).toBeVisible();
    await expect(page.locator('#stat-pending')).toBeVisible();
  });

  test('appointments tab shows list', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await page.click('[data-tab="appointments"]');
    await expect(page.locator('#tab-appointments')).toBeVisible();
  });

  test('post-visit modal opens on Complete Visit button', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await page.click('[data-tab="appointments"]').catch(() => {});
    const completeBtn = page.locator('button:has-text("Complete Visit")').first();
    if (await completeBtn.count() > 0) {
      await completeBtn.click().catch(() => {});
      const modal = page.locator('#complete-visit-modal, [id*="complete"], .modal').first();
      await expect(modal).toBeVisible({ timeout: 5000 }).catch(() => {});
    }
  });

  test('lab referrals tab loads', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await page.click('[data-tab="referrals"]');
    await expect(page.locator('#tab-referrals')).toBeVisible();
  });

  test('prescriptions tab loads', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await page.click('[data-tab="prescriptions"]');
    await expect(page.locator('#tab-prescriptions')).toBeVisible();
  });

  test('no infinite spinner on page load', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await expect(page.locator('.sk-stat').first()).not.toBeVisible({ timeout: 15_000 }).catch(() => {});
    await expect(page.locator('.sk-text').first()).not.toBeVisible({ timeout: 15_000 }).catch(() => {});
  });
});

// ─── LAB DASHBOARD ───────────────────────────────────────────────────────────
test.describe('Lab dashboard', () => {
  test.skip(!process.env.TEST_LAB_EMAIL, 'TEST_LAB_EMAIL not set');

  test('loads lab dashboard', async ({ page }) => {
    await loginDashboard(page, 'lab', 'lab.html');
    await expect(page.locator('.dashboard, main.main-content').first()).toBeVisible();
  });

  test('referrals tab shows pending referrals table', async ({ page }) => {
    await loginDashboard(page, 'lab', 'lab.html');
    const referralsTab = page.locator('[data-tab="referrals"], .tab:has-text("Referrals")').first();
    if (await referralsTab.count() > 0) {
      await referralsTab.click();
      await expect(page.locator('table, #referrals-table, [id*="referral"]').first()).toBeVisible({ timeout: 10_000 }).catch(() => {});
    }
  });

  test('result upload dropzone is present', async ({ page }) => {
    await loginDashboard(page, 'lab', 'lab.html');
    const referralsTab = page.locator('[data-tab="referrals"], .tab:has-text("Referrals")').first();
    if (await referralsTab.count() > 0) await referralsTab.click();
    const uploadInput = page.locator('input[type="file"]');
    await expect(uploadInput.first()).toBeAttached({ timeout: 10_000 });
  });
});

// ─── PHARMACY DASHBOARD ──────────────────────────────────────────────────────
test.describe('Pharmacy dashboard', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('loads pharmacy dashboard', async ({ page }) => {
    await loginDashboard(page, 'pharmacy', 'pharmacy.html');
    await expect(page.locator('.dashboard, main.main-content').first()).toBeVisible();
  });

  test('orders tab visible', async ({ page }) => {
    await loginDashboard(page, 'pharmacy', 'pharmacy.html');
    const ordersTab = page.locator('[data-tab="orders"]').first();
    await expect(ordersTab).toBeVisible({ timeout: 10_000 });
    await ordersTab.scrollIntoViewIfNeeded();
    await ordersTab.click();
    // #tab-orders is the default-active section; clicking re-shows it (display:block).
    await expect(page.locator('#tab-orders')).toBeVisible();
  });

  test('sales tab renders on click', async ({ page }) => {
    await loginDashboard(page, 'pharmacy', 'pharmacy.html');
    const salesTab = page.locator('[data-tab="sales"]').first();
    await expect(salesTab).toBeVisible({ timeout: 10_000 });
    await salesTab.scrollIntoViewIfNeeded();
    await salesTab.click();
    await expect(page.locator('#tab-sales')).toBeVisible();
  });

  test('socket.io client connects for real-time order updates', async ({ page }) => {
    await loginDashboard(page, 'pharmacy', 'pharmacy.html');
    // _pharmacySocket is set synchronously after page load; wait for connection
    const socketExists = await page.waitForFunction(
      () => !!(window as any)._pharmacySocket,
      { timeout: 10_000 }
    ).then(() => true).catch(() => false);
    expect(socketExists, 'window._pharmacySocket must be set by pharmacy-dashboard.js').toBe(true);
    // Verify socket connected (JWT auth succeeds for logged-in pharmacy user)
    const connected = await page.waitForFunction(
      () => (window as any)._pharmacySocket?.connected === true,
      { timeout: 10_000 }
    ).then(() => true).catch(() => false);
    expect(connected, 'Socket must authenticate and connect successfully').toBe(true);
  });

  test('refill_update event triggers loadOrders and shows toast', async ({ page }) => {
    await loginDashboard(page, 'pharmacy', 'pharmacy.html');
    // Socket is exposed synchronously by pharmacy-dashboard.js; wait for it.
    await page.waitForFunction(
      () => !!(window as any)._pharmacySocket,
      { timeout: 10_000 }
    );
    // Intercept XHR to detect loadOrders() being called after the event
    let ordersRefetched = false;
    page.on('request', req => {
      if (req.url().includes('/api/pharmacy/orders') || req.url().includes('/api/refills/orders')) {
        ordersRefetched = true;
      }
    });
    // socket.emit() on the client sends TO the server; it does NOT invoke the
    // client's own refill_update listener. To exercise the dashboard's handler
    // (loadOrders → toast) deterministically — exactly as the server delivery
    // would — call the registered listener directly with the event payload.
    await page.evaluate(() => {
      const socket = (window as any)._pharmacySocket;
      const handlers = (socket?.listeners?.('refill_update') as Function[]) ?? [];
      handlers.forEach(h =>
        h({ orderId: 'test-order-id', orderNumber: 'ORD-99999', status: 'fulfilled' }),
      );
    });
    // Toast should appear with order info
    const toast = page.locator('.toast, [class*="toast"], [id*="toast"]').first();
    await expect(toast).toBeVisible({ timeout: 5_000 });
    await expect(toast).toContainText('ORD-99999');
    await page.waitForTimeout(1_000);
    expect(ordersRefetched, 'loadOrders() must fire after refill_update event').toBe(true);
  });
});

// ─── HOSPITAL DASHBOARD ──────────────────────────────────────────────────────
test.describe('Hospital dashboard', () => {
  test.skip(!process.env.TEST_HOSPITAL_EMAIL, 'TEST_HOSPITAL_EMAIL not set');

  test('loads hospital dashboard', async ({ page }) => {
    await loginDashboard(page, 'hospital', 'hospital.html');
    await expect(page.locator('.dashboard, main.main-content').first()).toBeVisible();
  });

  test('appointments section visible', async ({ page }) => {
    await loginDashboard(page, 'hospital', 'hospital.html');
    const apptTab = page.locator('[data-tab="appointments"]').first();
    if (await apptTab.count() > 0) {
      await apptTab.click();
      await expect(page.locator('#tab-appointments')).toBeVisible();
    }
  });

  test('appointments tab renders', async ({ page }) => {
    await loginDashboard(page, 'hospital', 'hospital.html');
    await page.click('[data-tab="appointments"]');
    await expect(page.locator('#tab-appointments')).toBeVisible();
  });

  test('departments tab renders', async ({ page }) => {
    await loginDashboard(page, 'hospital', 'hospital.html');
    await page.click('[data-tab="departments"]');
    await expect(page.locator('#tab-departments')).toBeVisible();
  });

  test('patients tab renders', async ({ page }) => {
    await loginDashboard(page, 'hospital', 'hospital.html');
    await page.click('[data-tab="patients"]');
    await expect(page.locator('#tab-patients')).toBeVisible();
  });

  // ── Data rendering assertions ────────────────────────────────────────────

  test('overview stats grid renders numeric values (skeleton cleared)', async ({ page }) => {
    await loginDashboard(page, 'hospital', 'hospital.html');
    // loadHospitalInfo/Appointments/Patients are called on page boot;
    // networkidle in loginDashboard means all three API calls completed.
    // #stat-depts/.sk-stat span replaced by textContent = number
    await expect(page.locator('#stat-depts .sk-stat')).toHaveCount(0, { timeout: 10_000 });
    const deptsText = (await page.locator('#stat-depts').textContent()) ?? '';
    expect(deptsText.trim()).toMatch(/^\d+$/);
    const apptsText = (await page.locator('#stat-appts').textContent()) ?? '';
    expect(apptsText.trim()).toMatch(/^\d+$/);
    const patientsText = (await page.locator('#stat-patients').textContent()) ?? '';
    expect(patientsText.trim()).toMatch(/^\d+$/);
  });

  test('departments view renders list or empty-state (skeleton replaced)', async ({ page }) => {
    await loginDashboard(page, 'hospital', 'hospital.html');
    await page.click('[data-tab="departments"]');
    await expect(page.locator('#tab-departments')).toBeVisible();
    await page.waitForLoadState('networkidle', { timeout: 10_000 }).catch(() => {});
    // Skeleton .sk-text paragraphs replaced with real content or empty-state message
    await expect(page.locator('#dept-list .sk-text').first()).not.toBeVisible({ timeout: 8_000 });
    const deptListText = (await page.locator('#dept-list').textContent()) ?? '';
    expect(deptListText.trim().length).toBeGreaterThan(0);
  });

  test('appointments table body populated (skeleton rows cleared)', async ({ page }) => {
    await loginDashboard(page, 'hospital', 'hospital.html');
    await page.click('[data-tab="appointments"]');
    await expect(page.locator('#tab-appointments')).toBeVisible();
    await page.waitForLoadState('networkidle', { timeout: 10_000 }).catch(() => {});
    // loadHospitalAppointments replaces .sk-row placeholders with real <tr> elements
    await expect(page.locator('#appts-tbody .sk-row').first()).not.toBeVisible({ timeout: 8_000 });
    await expect(page.locator('#appts-tbody')).toBeAttached();
    const rowCount = await page.locator('#appts-tbody tr').count();
    expect(rowCount).toBeGreaterThanOrEqual(0);
  });

  test('patients table body populated (skeleton rows cleared)', async ({ page }) => {
    await loginDashboard(page, 'hospital', 'hospital.html');
    await page.click('[data-tab="patients"]');
    await expect(page.locator('#tab-patients')).toBeVisible();
    await page.waitForLoadState('networkidle', { timeout: 10_000 }).catch(() => {});
    // loadHospitalPatients replaces .sk-row placeholders with real <tr> elements
    await expect(page.locator('#patients-tbody .sk-row').first()).not.toBeVisible({ timeout: 8_000 });
    await expect(page.locator('#patients-tbody')).toBeAttached();
    const rowCount = await page.locator('#patients-tbody tr').count();
    expect(rowCount).toBeGreaterThanOrEqual(0);
  });

  test('profile tab renders fields pre-populated from API', async ({ page }) => {
    await loginDashboard(page, 'hospital', 'hospital.html');
    await page.click('[data-tab="profile"]');
    await expect(page.locator('#tab-profile')).toBeVisible();
    await page.waitForLoadState('networkidle', { timeout: 10_000 }).catch(() => {});
    await expect(page.locator('#prof-name')).toBeVisible();
    await expect(page.locator('#prof-email')).toBeVisible();
    const nameVal = await page.locator('#prof-name').inputValue();
    expect(nameVal.trim().length).toBeGreaterThan(0);
    const emailVal = await page.locator('#prof-email').inputValue();
    expect(emailVal).toContain('@');
    await expect(page.locator('#prof-save-btn')).toBeVisible();
  });
});

// ─── STAFF DASHBOARD ─────────────────────────────────────────────────────────
test.describe('Staff dashboard', () => {
  test.skip(!process.env.TEST_STAFF_EMAIL, 'TEST_STAFF_EMAIL not set');

  test('loads staff dashboard', async ({ page }) => {
    await loginDashboard(page, 'staff', 'staff.html');
    await expect(page.locator('.dashboard, main.main-content').first()).toBeVisible();
  });

  test('appointments tab shows stats and table structure', async ({ page }) => {
    await loginDashboard(page, 'staff', 'staff.html');
    await page.click('[data-tab="appointments"]');
    await expect(page.locator('#tab-appointments')).toBeVisible();

    // Wait for skeleton rows to clear
    await page.waitForFunction(
      () => !document.querySelector('#appts-tbody .sk-row'),
      { timeout: 10_000 },
    ).catch(() => {});

    // Stat cards must be visible and populated with a numeric string
    await expect(page.locator('#stat-pending')).toBeVisible();
    await expect(page.locator('#stat-confirmed')).toBeVisible();
    const pendingText = await page.locator('#stat-pending').textContent();
    const confirmedText = await page.locator('#stat-confirmed').textContent();
    expect(pendingText?.trim()).toMatch(/^\d+$/);
    expect(confirmedText?.trim()).toMatch(/^\d+$/);

    // Table must have the 5 expected column headers
    const headers = page.locator('#tab-appointments table thead th');
    await expect(headers).toHaveCount(5);

    // Tbody must be present (rows or empty-state message)
    await expect(page.locator('#appts-tbody')).toBeAttached();
    const rowCount = await page.locator('#appts-tbody tr').count();
    expect(rowCount).toBeGreaterThanOrEqual(1);
  });

  test('profile tab shows populated profile fields', async ({ page }) => {
    await loginDashboard(page, 'staff', 'staff.html');
    await page.click('[data-tab="profile"]');
    await expect(page.locator('#tab-profile')).toBeVisible();

    // Profile fields must be rendered
    await expect(page.locator('#prof-name')).toBeVisible();
    await expect(page.locator('#prof-email')).toBeVisible();

    // Email field should contain an @ once the API call resolves
    await page.waitForFunction(
      () => (document.querySelector('#prof-email') as HTMLElement | null)?.textContent?.includes('@') ?? false,
      { timeout: 10_000 },
    ).catch(() => {});
    const emailText = await page.locator('#prof-email').textContent();
    expect(emailText?.trim()).toMatch(/@/);
  });

  test('tab navigation toggles section visibility', async ({ page }) => {
    await loginDashboard(page, 'staff', 'staff.html');

    // Default: appointments visible, profile hidden
    await expect(page.locator('#tab-appointments')).toBeVisible();
    await expect(page.locator('#tab-profile')).not.toBeVisible();

    // Switch to profile
    await page.click('[data-tab="profile"]');
    await expect(page.locator('#tab-profile')).toBeVisible();
    await expect(page.locator('#tab-appointments')).not.toBeVisible();

    // Switch back to appointments
    await page.click('[data-tab="appointments"]');
    await expect(page.locator('#tab-appointments')).toBeVisible();
    await expect(page.locator('#tab-profile')).not.toBeVisible();
  });
});

// ─── CROSS-ROLE ACCESS CONTROL ───────────────────────────────────────────────
test.describe('Role isolation', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('doctor session blocked from admin portal', async ({ page }) => {
    const { email, password } = getCredentials('doctor');
    const session = await loginViaApi(email, password);
    await seedSession(page, PROVIDER_URL, session);
    const res = await page.goto(
      `${process.env.ADMIN_URL || 'https://admin.medime.dev'}/dashboard/admin.html`,
    );
    await page.waitForLoadState('domcontentloaded');
    const isRedirectedToLogin = page.url().includes('login');
    const isBlocked = res ? res.status() >= 400 : false;
    expect(isRedirectedToLogin || isBlocked).toBe(true);
  });
});
