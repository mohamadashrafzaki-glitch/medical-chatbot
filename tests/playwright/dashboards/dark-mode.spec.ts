/**
 * Dark Mode E2E Tests
 * Verifies dark theme (data-theme="dark") is applied across dashboards
 * when localStorage medime-theme=dark is seeded before page scripts run.
 *
 * Requires same env vars as the dashboard suites:
 *   TEST_DOCTOR_EMAIL, TEST_LAB_EMAIL, ADMIN_EMAIL, TEST_PASSWORD, ADMIN_PASSWORD
 */
import { test, expect, Page } from '@playwright/test';
import { PROVIDER_URL, ADMIN_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

const PUBLIC_URL = process.env.PUBLIC_URL || 'https://medime.dev';

test.use({ colorScheme: 'dark' });

async function loginDark(page: Page, role: string, baseUrl: string, dashPath: string) {
  // Seed localStorage before any page script runs so theme.js reads 'dark' on first paint
  await page.addInitScript(() => {
    localStorage.setItem('medime-theme', 'dark');
  });
  const { email, password } = getCredentials(role);
  const session = await loginViaApi(email, password);
  await seedSession(page, baseUrl, session);
  await page.goto(`${baseUrl}/dashboard/${dashPath}`, { waitUntil: 'domcontentloaded' });
  await page.waitForLoadState('networkidle', { timeout: 20_000 });
}

async function assertDarkTheme(page: Page) {
  const theme = await page.evaluate(() =>
    document.documentElement.getAttribute('data-theme'),
  );
  expect(theme).toBe('dark');

  // Verify the CSS token for dark background is active
  const bg = await page.evaluate(() =>
    getComputedStyle(document.documentElement).getPropertyValue('--bg').trim(),
  );
  expect(bg).toBe('#0d1117');
}

// ─── DOCTOR DASHBOARD ────────────────────────────────────────────────────────
test.describe('Dark mode — Doctor dashboard', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('dark theme applied on load', async ({ page }) => {
    await loginDark(page, 'doctor', PROVIDER_URL, 'doctor.html');
    await assertDarkTheme(page);
  });

  test('dark theme persists after tab switch', async ({ page }) => {
    await loginDark(page, 'doctor', PROVIDER_URL, 'doctor.html');
    await page.click('[data-tab="appointments"]').catch(() => {});
    await assertDarkTheme(page);
  });
});

// ─── LAB DASHBOARD ───────────────────────────────────────────────────────────
test.describe('Dark mode — Lab dashboard', () => {
  test.skip(!process.env.TEST_LAB_EMAIL, 'TEST_LAB_EMAIL not set');

  test('dark theme applied on load', async ({ page }) => {
    await loginDark(page, 'lab', PROVIDER_URL, 'lab.html');
    await assertDarkTheme(page);
  });
});

// ─── PHARMACY DASHBOARD ──────────────────────────────────────────────────────
test.describe('Dark mode — Pharmacy dashboard', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('dark theme applied on load', async ({ page }) => {
    await loginDark(page, 'pharmacy', PROVIDER_URL, 'pharmacy.html');
    await assertDarkTheme(page);
  });
});

// ─── LANDING PAGES (public, no auth required) ────────────────────────────────
test.describe('Dark mode — Landing pages', () => {
  test.skip(!process.env.PUBLIC_URL, 'PUBLIC_URL not set — skipping public landing page tests');

  test('index.html has theme-toggle button', async ({ page }) => {
    await page.goto(`${PUBLIC_URL}/`, { waitUntil: 'domcontentloaded' });
    const btn = page.locator('.theme-toggle').first();
    await expect(btn).toBeVisible();
  });

  test('index.html: dark localStorage → data-theme=dark on load', async ({ page }) => {
    await page.addInitScript(() => { localStorage.setItem('medime-theme', 'dark'); });
    await page.goto(`${PUBLIC_URL}/`, { waitUntil: 'domcontentloaded' });
    const theme = await page.evaluate(() => document.documentElement.getAttribute('data-theme'));
    expect(theme).toBe('dark');
  });

  test('landing.html has theme-toggle button', async ({ page }) => {
    await page.goto(`${PUBLIC_URL}/landing.html`, { waitUntil: 'domcontentloaded' });
    const btn = page.locator('.theme-toggle').first();
    await expect(btn).toBeVisible();
  });

  test('landing.html: dark localStorage → data-theme=dark on load', async ({ page }) => {
    await page.addInitScript(() => { localStorage.setItem('medime-theme', 'dark'); });
    await page.goto(`${PUBLIC_URL}/landing.html`, { waitUntil: 'domcontentloaded' });
    const theme = await page.evaluate(() => document.documentElement.getAttribute('data-theme'));
    expect(theme).toBe('dark');
  });
});

// ─── AUTH PAGES ──────────────────────────────────────────────────────────────
test.describe('Dark mode — Auth pages', () => {
  test.skip(!process.env.ADMIN_EMAIL, 'ADMIN_EMAIL not set — skipping auth page dark mode tests');

  for (const path of ['login.html', 'forgot-password.html', 'reset-password.html', 'verify-email.html']) {
    test(`${path}: fixed theme-toggle button present`, async ({ page }) => {
      await page.goto(`${PROVIDER_URL}/${path}`, { waitUntil: 'domcontentloaded' });
      const btn = page.locator('.theme-toggle-fixed').first();
      await expect(btn).toBeVisible();
    });

    test(`${path}: dark localStorage → data-theme=dark on load`, async ({ page }) => {
      await page.addInitScript(() => { localStorage.setItem('medime-theme', 'dark'); });
      await page.goto(`${PROVIDER_URL}/${path}`, { waitUntil: 'domcontentloaded' });
      const theme = await page.evaluate(() => document.documentElement.getAttribute('data-theme'));
      expect(theme).toBe('dark');
    });
  }
});

// ─── ADMIN DASHBOARD ─────────────────────────────────────────────────────────
test.describe('Dark mode — Admin dashboard', () => {
  test.skip(!process.env.ADMIN_EMAIL, 'ADMIN_EMAIL not set');

  test('dark theme applied on load', async ({ page }) => {
    await loginDark(page, 'admin', ADMIN_URL, 'admin.html');
    await assertDarkTheme(page);
  });

  test('theme toggle switches from dark to light', async ({ page }) => {
    await loginDark(page, 'admin', ADMIN_URL, 'admin.html');
    await assertDarkTheme(page);

    const toggleBtn = page.locator('.theme-toggle').first();
    if (await toggleBtn.count() > 0) {
      await toggleBtn.click();
      const afterLight = await page.evaluate(() =>
        document.documentElement.getAttribute('data-theme'),
      );
      expect(afterLight).toBe('light');

      // Toggle back — should restore dark
      await toggleBtn.click();
      await assertDarkTheme(page);
    }
  });

  test('localStorage medime-theme=dark persists across tab navigations', async ({ page }) => {
    await loginDark(page, 'admin', ADMIN_URL, 'admin.html');
    await assertDarkTheme(page);

    const usersTab = page.locator('[data-tab="users"], .nav-item:has-text("Users")').first();
    if (await usersTab.count() > 0) {
      await usersTab.click();
      await assertDarkTheme(page);
    }
  });
});

// ─── LOCALSTORAGE PERSISTENCE ACROSS FULL PAGE RELOAD ────────────────────────
test.describe('Dark mode — localStorage persistence across reload', () => {
  test.skip(!process.env.ADMIN_EMAIL, 'ADMIN_EMAIL not set');

  async function loginClean(page: Page) {
    const { email, password } = getCredentials('admin');
    const session = await loginViaApi(email, password);
    await seedSession(page, ADMIN_URL, session);
    await page.goto(`${ADMIN_URL}/dashboard/admin.html`, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });
  }

  test('toggle button present in admin dashboard', async ({ page }) => {
    await loginClean(page);
    await expect(page.locator('.theme-toggle').first()).toBeVisible({ timeout: 10_000 });
  });

  test('clicking toggle activates dark mode and localStorage key persists after reload', async ({ page }) => {
    await loginClean(page);

    // Ensure clean light-mode start
    await page.evaluate(() => localStorage.removeItem('medime-theme'));
    await page.reload({ waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });

    const toggle = page.locator('.theme-toggle').first();
    await toggle.click();

    const themeAfterClick = await page.evaluate(() =>
      document.documentElement.getAttribute('data-theme')
    );
    expect(themeAfterClick).toBe('dark');

    const storedAfterClick = await page.evaluate(() =>
      localStorage.getItem('medime-theme')
    );
    expect(storedAfterClick).toBe('dark');

    await page.reload({ waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });

    const themeAfterReload = await page.evaluate(() =>
      document.documentElement.getAttribute('data-theme')
    );
    expect(themeAfterReload).toBe('dark');
  });

  test('direct localStorage set survives a full page reload', async ({ page }) => {
    await loginClean(page);
    await page.evaluate(() => localStorage.setItem('medime-theme', 'dark'));
    await page.reload({ waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });

    const theme = await page.evaluate(() =>
      document.documentElement.getAttribute('data-theme')
    );
    expect(theme).toBe('dark');
  });

  test('toggling back to light mode persists after reload', async ({ page }) => {
    // Start in dark mode
    const { email, password } = getCredentials('admin');
    const session = await loginViaApi(email, password);
    await seedSession(page, ADMIN_URL, session);
    await page.addInitScript(() => { localStorage.setItem('medime-theme', 'dark'); });
    await page.goto(`${ADMIN_URL}/dashboard/admin.html`, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });

    const toggle = page.locator('.theme-toggle').first();
    await toggle.click();

    const themeAfterToggle = await page.evaluate(() =>
      document.documentElement.getAttribute('data-theme')
    );
    expect(themeAfterToggle).toBe('light');

    const storedAfterToggle = await page.evaluate(() =>
      localStorage.getItem('medime-theme')
    );
    expect(storedAfterToggle).toBe('light');

    await page.reload({ waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });

    const themeAfterReload = await page.evaluate(() =>
      document.documentElement.getAttribute('data-theme')
    );
    expect(themeAfterReload).not.toBe('dark');
  });
});
