/**
 * Accessibility audit — axe-core scans for each dashboard URL.
 * Requires role credentials via env vars (same as other suites).
 * Violations are reported; critical/serious fail the test.
 */
import { test, expect } from '@playwright/test';
import AxeBuilder from '@axe-core/playwright';
import { ADMIN_URL, PROVIDER_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

type AxeResults = Awaited<ReturnType<AxeBuilder['analyze']>>;

function assertNoViolations(results: AxeResults) {
  const blocking = results.violations.filter(
    (v) => v.impact === 'critical' || v.impact === 'serious',
  );
  if (blocking.length === 0) return;
  const summary = blocking
    .map((v) => `[${v.impact}] ${v.id}: ${v.description} (${v.nodes.length} node(s))`)
    .join('\n');
  expect(blocking, `Accessibility violations:\n${summary}`).toHaveLength(0);
}

// ─── Admin dashboard ──────────────────────────────────────────────────────────

test.describe('a11y: admin dashboard', () => {
  test.skip(!process.env.ADMIN_EMAIL, 'ADMIN_EMAIL not set');

  test('admin.html has no critical/serious violations', async ({ page }) => {
    const { email, password } = getCredentials('admin');
    const session = await loginViaApi(email, password);
    await seedSession(page, ADMIN_URL, session);
    await page.goto(`${ADMIN_URL}/dashboard/admin.html`, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });

    const results = await new AxeBuilder({ page }).analyze();
    assertNoViolations(results);
  });
});

// ─── Provider dashboards ──────────────────────────────────────────────────────

const providerRoles: Array<{ role: string; page: string; envVar: string }> = [
  { role: 'doctor',   page: 'doctor.html',   envVar: 'TEST_DOCTOR_EMAIL' },
  { role: 'lab',      page: 'lab.html',      envVar: 'TEST_LAB_EMAIL' },
  { role: 'pharmacy', page: 'pharmacy.html', envVar: 'TEST_PHARMACY_EMAIL' },
  { role: 'hospital', page: 'hospital.html', envVar: 'TEST_HOSPITAL_EMAIL' },
  { role: 'staff',    page: 'staff.html',    envVar: 'TEST_STAFF_EMAIL' },
];

for (const { role, page: dashPage, envVar } of providerRoles) {
  test.describe(`a11y: ${role} dashboard`, () => {
    test.skip(!process.env[envVar], `${envVar} not set`);

    test(`${dashPage} has no critical/serious violations`, async ({ page }) => {
      const { email, password } = getCredentials(role);
      const session = await loginViaApi(email, password);
      await seedSession(page, PROVIDER_URL, session);
      await page.goto(`${PROVIDER_URL}/dashboard/${dashPage}`, {
        waitUntil: 'domcontentloaded',
      });
      await page.waitForLoadState('networkidle', { timeout: 20_000 });

      const results = await new AxeBuilder({ page }).analyze();
      assertNoViolations(results);
    });
  });
}

// ─── Login pages (unauthenticated) ───────────────────────────────────────────

test.describe('a11y: login pages', () => {
  test('admin login page has no critical/serious violations', async ({ page }) => {
    await page.goto(`${ADMIN_URL}/login.html`, { waitUntil: 'domcontentloaded' });
    const results = await new AxeBuilder({ page }).analyze();
    assertNoViolations(results);
  });

  test('provider login page has no critical/serious violations', async ({ page }) => {
    await page.goto(`${PROVIDER_URL}/login.html`, { waitUntil: 'domcontentloaded' });
    const results = await new AxeBuilder({ page }).analyze();
    assertNoViolations(results);
  });
});
