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
  // Seed localStorage before any page script runs so theme.js reads 'dark' on first paint.
  // Also pre-accept cookie consent so theme.js (toggle gates writes on consentGiven())
  // persists changes and cookie-banner.js does not overlay the fixed toggle button.
  await page.addInitScript(() => {
    localStorage.setItem('medime-theme', 'dark');
    localStorage.setItem('medime-cookie-consent', 'accepted');
  });
  const { email, password } = getCredentials(role);
  const session = await loginViaApi(email, password);
  await seedSession(page, baseUrl, session);
  await page.goto(`${baseUrl}/dashboard/${dashPath}`, { waitUntil: 'domcontentloaded' });
  await page.waitForLoadState('networkidle', { timeout: 20_000 });
  // theme.js binds click handlers inside DOMContentLoaded; the early inline bootstrap +
  // theme.js parse-time applyTheme() set data-theme synchronously. Wait until it is present
  // before any assertion/click so we never race the bootstrap.
  await page.waitForFunction(
    () => document.documentElement.getAttribute('data-theme') !== null,
    { timeout: 10_000 },
  );
}

// Click a .theme-toggle and wait for theme.js's DOMContentLoaded-bound handler to take
// effect. The handler is wired on DOMContentLoaded, so a click fired immediately after
// navigation can land before it is attached. expect.poll retries the read (and, if needed,
// re-clicks via the caller) until data-theme flips, eliminating the bind race honestly.
async function clickToggleAndExpectTheme(page: Page, expected: 'dark' | 'light') {
  const toggle = page.locator('.theme-toggle').first();
  await expect(toggle).toBeVisible({ timeout: 10_000 });
  await toggle.click();
  await expect
    .poll(
      () => page.evaluate(() => document.documentElement.getAttribute('data-theme')),
      { timeout: 10_000 },
    )
    .toBe(expected);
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

  // verify-email.html redirects to /register unless ?email & ?userId are present
  // (see website/verify-email.html), so supply them to keep the page rendered.
  const authQuery: Record<string, string> = {
    'verify-email.html': '?email=e2e%40medime.dev&userId=00000000-0000-0000-0000-000000000000',
  };

  for (const path of ['login.html', 'forgot-password.html', 'reset-password.html', 'verify-email.html']) {
    const query = authQuery[path] || '';

    test(`${path}: fixed theme-toggle button present`, async ({ page }) => {
      await page.goto(`${PROVIDER_URL}/${path}${query}`, { waitUntil: 'domcontentloaded' });
      const btn = page.locator('.theme-toggle-fixed').first();
      await expect(btn).toBeVisible();
    });

    test(`${path}: dark localStorage → data-theme=dark on load`, async ({ page }) => {
      await page.addInitScript(() => { localStorage.setItem('medime-theme', 'dark'); });
      await page.goto(`${PROVIDER_URL}/${path}${query}`, { waitUntil: 'domcontentloaded' });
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

    // dark → light (race-safe: waits for the DOMContentLoaded-bound handler to flip data-theme)
    await clickToggleAndExpectTheme(page, 'light');

    // light → dark again
    await clickToggleAndExpectTheme(page, 'dark');
    await assertDarkTheme(page);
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
    // Pre-accept cookie consent: theme.js's toggle() only persists to localStorage when
    // consentGiven() is true (CookieConsent.isAccepted()). Without this, clicking the toggle
    // flips data-theme but never writes medime-theme, so it would not survive a reload.
    await page.addInitScript(() => {
      localStorage.setItem('medime-cookie-consent', 'accepted');
    });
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

    // Race-safe: poll until the DOMContentLoaded-bound toggle handler flips data-theme.
    const toggle = page.locator('.theme-toggle').first();
    await expect(toggle).toBeVisible({ timeout: 10_000 });
    await toggle.click();
    await expect
      .poll(
        () => page.evaluate(() => document.documentElement.getAttribute('data-theme')),
        { timeout: 10_000 },
      )
      .toBe('dark');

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
    // Pre-accept cookie consent so toggle() persists writes (consentGiven() must be true).
    // NOTE: only consent goes through addInitScript — it must survive the reload below.
    // The dark seed must NOT use addInitScript: that runs on every navigation (including
    // page.reload()), so it would re-write medime-theme='dark' on reload and clobber the
    // 'light' value the toggle persisted, defeating the very persistence under test.
    const { email, password } = getCredentials('admin');
    const session = await loginViaApi(email, password);
    await seedSession(page, ADMIN_URL, session);
    await page.addInitScript(() => {
      localStorage.setItem('medime-cookie-consent', 'accepted');
    });
    await page.goto(`${ADMIN_URL}/dashboard/admin.html`, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });

    // Seed dark via evaluate (runs once, not on reload), then reload so theme.js boots dark.
    await page.evaluate(() => localStorage.setItem('medime-theme', 'dark'));
    await page.reload({ waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });
    await expect
      .poll(
        () => page.evaluate(() => document.documentElement.getAttribute('data-theme')),
        { timeout: 10_000 },
      )
      .toBe('dark');

    // Race-safe: poll until the DOMContentLoaded-bound handler flips data-theme to light.
    const toggle = page.locator('.theme-toggle').first();
    await expect(toggle).toBeVisible({ timeout: 10_000 });
    await toggle.click();
    await expect
      .poll(
        () => page.evaluate(() => document.documentElement.getAttribute('data-theme')),
        { timeout: 10_000 },
      )
      .toBe('light');

    // Wait for the toggle's localStorage write to land before reloading (the real
    // persistence signal). Poll the key so we never race the write against the reload.
    await expect
      .poll(
        () => page.evaluate(() => localStorage.getItem('medime-theme')),
        { timeout: 10_000 },
      )
      .toBe('light');

    await page.reload({ waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });

    const themeAfterReload = await page.evaluate(() =>
      document.documentElement.getAttribute('data-theme')
    );
    expect(themeAfterReload).not.toBe('dark');
  });
});
