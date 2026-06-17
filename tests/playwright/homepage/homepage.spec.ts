/**
 * Homepage design verification tests.
 * Loads website/index.html directly via setContent (no server required).
 * Verifies high-tech dark-themed design elements are present.
 */
import { test, expect } from '@playwright/test';
import * as fs from 'fs';
import * as path from 'path';

const indexHtml = path.resolve(__dirname, '../../../website/index.html');

test.describe('Homepage — high-tech dark design', () => {
  test.beforeEach(async ({ page }) => {
    const html = fs.readFileSync(indexHtml, 'utf8');
    await page.setContent(html, { waitUntil: 'domcontentloaded' });
  });

  test('dark background CSS variable is set', async ({ page }) => {
    const bg = await page.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--bg').trim()
    );
    expect(bg).toBe('#07090C');
  });

  test('hero gradient text contains two lines', async ({ page }) => {
    const line1 = page.locator('.hero-title .line1');
    const line2 = page.locator('.hero-title .line2');
    await expect(line1).toBeVisible();
    await expect(line2).toBeVisible();
    const text2 = await line2.textContent();
    expect(text2?.trim()).toBe('as one system');
  });

  test('animated badge is present in hero', async ({ page }) => {
    await expect(page.locator('.hero-badge')).toBeVisible();
    await expect(page.locator('.hero-badge-orb')).toBeVisible();
    const badgeText = await page.locator('.hero-badge').textContent();
    expect(badgeText?.toLowerCase()).toContain('medical');
  });

  test('primary CTA button routes to coming-soon (apps not yet published)', async ({ page }) => {
    const btn = page.locator('.btn-hero-primary').first();
    await expect(btn).toBeVisible();
    const href = await btn.getAttribute('href');
    expect(href).toContain('coming-soon');
  });

  test('provider sign-in button is present', async ({ page }) => {
    const btn = page.locator('.btn-hero-ghost');
    await expect(btn).toBeVisible();
    const href = await btn.getAttribute('href');
    expect(href).toContain('coming-soon');
  });

  test('marquee bar renders with tech metrics', async ({ page }) => {
    await expect(page.locator('.marquee-bar')).toBeVisible();
    const items = page.locator('.marquee-item');
    const count = await items.count();
    expect(count).toBeGreaterThanOrEqual(8);
  });

  test('features grid has 6 numbered cards', async ({ page }) => {
    const cards = page.locator('.feature-card');
    expect(await cards.count()).toBe(6);
    const nums = page.locator('.feature-num');
    const firstNum = await nums.first().textContent();
    expect(firstNum?.trim()).toBe('01');
    const lastNum = await nums.last().textContent();
    expect(lastNum?.trim()).toBe('06');
  });

  test('benefit tags are rendered without technical jargon', async ({ page }) => {
    const tags = page.locator('.tech-tag');
    const count = await tags.count();
    expect(count).toBeGreaterThanOrEqual(6);
    const allText = await page.locator('.tech-tags').textContent();
    expect(allText).toContain('Always Encrypted');
    expect(allText).toContain('HIPAA Compliant');
    expect(allText).not.toContain('PostgreSQL');
    expect(allText).not.toContain('AES-256-CBC');
    expect(allText).not.toContain('Socket.IO');
    expect(allText).not.toContain('Node.js');
  });

  test('provider card has CTA linked to sales email', async ({ page }) => {
    await expect(page.locator('.provider-card')).toBeVisible();
    await expect(page.locator('.btn-provider')).toBeVisible();
    const href = await page.locator('.btn-provider').getAttribute('href');
    expect(href).toContain('mailto:sales@medime.dev');
  });

  test('CTA section for patients is present', async ({ page }) => {
    await expect(page.locator('#patients')).toBeVisible();
    await expect(page.locator('.cta-section')).toBeVisible();
    const title = await page.locator('.cta-title').textContent();
    expect(title?.toLowerCase()).toContain('health');
  });

  test('nav links are rendered', async ({ page }) => {
    await expect(page.locator('nav')).toBeVisible();
    await expect(page.locator('.nav-links a')).toHaveCount(3);
    await expect(page.locator('.btn-primary-sm')).toBeVisible();
  });

  test('footer has logo and links', async ({ page }) => {
    await expect(page.locator('footer')).toBeVisible();
    await expect(page.locator('footer .logo-mark')).toBeVisible();
    const links = page.locator('.footer-links a');
    expect(await links.count()).toBeGreaterThanOrEqual(4);
  });

  test('footer has all six legal links', async ({ page }) => {
    const footer = page.locator('footer');
    await expect(footer.locator('a[href="/privacy"]')).toBeVisible();
    await expect(footer.locator('a[href="/terms"]')).toBeVisible();
    await expect(footer.locator('a[href="/cookies"]')).toBeVisible();
    await expect(footer.locator('a[href="/disclaimer"]')).toBeVisible();
    await expect(footer.locator('a[href="/hipaa"]')).toBeVisible();
    await expect(footer.locator('a[href="/refund"]')).toBeVisible();
  });

  test('accent color CSS variable matches brand teal', async ({ page }) => {
    const accent = await page.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--accent').trim()
    );
    expect(accent).toBe('#2DD4BF');
  });
});
