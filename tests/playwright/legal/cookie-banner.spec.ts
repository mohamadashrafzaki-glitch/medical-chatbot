/**
 * Cookie consent banner tests.
 * Uses page.addInitScript to seed localStorage before page scripts run,
 * then routes a fake URL to serve the JS inline (no live server needed).
 */
import { test, expect } from '@playwright/test';
import * as fs from 'fs';
import * as path from 'path';

const cookieBannerJs = fs.readFileSync(
  path.resolve(__dirname, '../../../website/js/cookie-banner.js'),
  'utf8',
);
const themeJs = fs.readFileSync(
  path.resolve(__dirname, '../../../website/js/theme.js'),
  'utf8',
);

const TEST_ORIGIN = 'http://medime-test.local';

function bannerHtml() {
  return `<!DOCTYPE html><html><head></head><body>
<script>${cookieBannerJs}</script></body></html>`;
}

function themeHtml() {
  return `<!DOCTYPE html><html><head></head><body>
<button class="theme-toggle"></button>
<script>${cookieBannerJs}</script>
<script>${themeJs}</script></body></html>`;
}

let routeCount = 0;
async function load(
  page: import('@playwright/test').Page,
  html: string,
  seed?: () => void,
) {
  const url = `${TEST_ORIGIN}/page-${++routeCount}`;
  if (seed) await page.addInitScript(seed);
  else await page.addInitScript(() => localStorage.clear());
  await page.route(url, (route) => route.fulfill({ contentType: 'text/html', body: html }));
  await page.goto(url, { waitUntil: 'domcontentloaded' });
}

// ── Banner behaviour ──────────────────────────────────────────────────────────

test.describe('Cookie consent banner', () => {
  test('shows banner when no consent stored', async ({ page }) => {
    await load(page, bannerHtml());
    await expect(page.locator('#cookie-banner')).toBeVisible();
  });

  test('does not show banner when consent is accepted', async ({ page }) => {
    await load(page, bannerHtml(), () => {
      localStorage.clear();
      localStorage.setItem('medime-cookie-consent', 'accepted');
    });
    await expect(page.locator('#cookie-banner')).not.toBeAttached();
  });

  test('does not show banner when consent is rejected', async ({ page }) => {
    await load(page, bannerHtml(), () => {
      localStorage.clear();
      localStorage.setItem('medime-cookie-consent', 'rejected');
    });
    await expect(page.locator('#cookie-banner')).not.toBeAttached();
  });

  test('accept button stores accepted and removes banner', async ({ page }) => {
    await load(page, bannerHtml());
    await page.click('#cookie-accept');
    const consent = await page.evaluate(() => localStorage.getItem('medime-cookie-consent'));
    expect(consent).toBe('accepted');
    await expect(page.locator('#cookie-banner')).not.toBeAttached();
  });

  test('reject button stores rejected and removes banner', async ({ page }) => {
    await load(page, bannerHtml());
    await page.click('#cookie-reject');
    const consent = await page.evaluate(() => localStorage.getItem('medime-cookie-consent'));
    expect(consent).toBe('rejected');
    await expect(page.locator('#cookie-banner')).not.toBeAttached();
  });

  test('CookieConsent.isAccepted returns true after accept', async ({ page }) => {
    await load(page, bannerHtml());
    await page.click('#cookie-accept');
    const accepted = await page.evaluate(() => (window as any).CookieConsent.isAccepted());
    expect(accepted).toBe(true);
  });

  test('CookieConsent.isAccepted returns false after reject', async ({ page }) => {
    await load(page, bannerHtml());
    await page.click('#cookie-reject');
    const accepted = await page.evaluate(() => (window as any).CookieConsent.isAccepted());
    expect(accepted).toBe(false);
  });

  test('banner has correct ARIA attributes', async ({ page }) => {
    await load(page, bannerHtml());
    const banner = page.locator('#cookie-banner');
    await expect(banner).toHaveAttribute('role', 'dialog');
    await expect(banner).toHaveAttribute('aria-label', 'Cookie consent');
    await expect(page.locator('#cookie-accept')).toHaveAttribute('aria-label', 'Accept cookies');
    await expect(page.locator('#cookie-reject')).toHaveAttribute('aria-label', 'Reject non-essential cookies');
  });
});

// ── theme.js localStorage gate ────────────────────────────────────────────────

test.describe('theme.js localStorage gate', () => {
  test('toggle does NOT write medime-theme when consent rejected', async ({ page }) => {
    await load(page, themeHtml());
    await page.click('#cookie-reject');
    await page.click('.theme-toggle');
    const stored = await page.evaluate(() => localStorage.getItem('medime-theme'));
    expect(stored).toBeNull();
  });

  test('toggle DOES write medime-theme when consent accepted', async ({ page }) => {
    await load(page, themeHtml());
    await page.click('#cookie-accept');
    await page.click('.theme-toggle');
    const stored = await page.evaluate(() => localStorage.getItem('medime-theme'));
    expect(stored).not.toBeNull();
  });

  test('cookieConsentGranted event persists current theme', async ({ page }) => {
    await load(page, themeHtml());
    // Set dark theme visually without storage (no consent yet)
    await page.evaluate(() => document.documentElement.setAttribute('data-theme', 'dark'));
    await page.click('#cookie-accept');
    const stored = await page.evaluate(() => localStorage.getItem('medime-theme'));
    expect(stored).toBe('dark');
  });

  test('toggle changes data-theme attribute regardless of consent', async ({ page }) => {
    await load(page, themeHtml());
    await page.click('#cookie-reject');
    const before = await page.evaluate(() => document.documentElement.getAttribute('data-theme'));
    await page.click('.theme-toggle');
    const after = await page.evaluate(() => document.documentElement.getAttribute('data-theme'));
    // Both should be non-null and different
    expect(before).not.toBeNull();
    expect(after).not.toBeNull();
    expect(after).not.toBe(before);
  });
});
