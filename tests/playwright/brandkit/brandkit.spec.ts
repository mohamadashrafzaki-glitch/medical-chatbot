/**
 * Brand Kit System tests — loads website/brandkit.html directly (no server needed).
 * Verifies canonical Clarity 2026 kit, archived legacy kits, light/dark mode toggle,
 * palette/typography/spacing panels.
 *
 * Canonical brand tokens: primary #00C9A7, secondary #1A7FFF
 */
import { test, expect } from '@playwright/test';
import * as fs from 'fs';
import * as path from 'path';

const brandkitHtml = path.resolve(__dirname, '../../../website/brandkit.html');

test.describe('Brand Kit System — brandkit.html', () => {
  test.beforeEach(async ({ page }) => {
    const html = fs.readFileSync(brandkitHtml, 'utf8');
    await page.setContent(html, { waitUntil: 'domcontentloaded' });
  });

  // ── Structure ──────────────────────────────────────────────────────────

  test('renders kit selector with Clarity active and 10 archived legacy kits', async ({ page }) => {
    const allTabs = page.locator('[data-testid="kit-tabs"] .kit-tab');
    await expect(allTabs).toHaveCount(11);

    const activeTab = page.locator('.kit-tab.active');
    await expect(activeTab).toHaveText('Clarity 2026');

    const archivedTabs = page.locator('.kit-tab.archived');
    await expect(archivedTabs).toHaveCount(10);
  });

  test('renders all 9 brand panels', async ({ page }) => {
    const panels = [
      'panel-logo', 'panel-variants', 'panel-digital', 'panel-essence',
      'panel-colors', 'panel-type', 'panel-applications', 'panel-direction',
      'panel-spacing',
    ];
    for (const testid of panels) {
      await expect(page.locator(`[data-testid="${testid}"]`)).toBeVisible();
    }
  });

  test('renders mode toggle control', async ({ page }) => {
    await expect(page.locator('[data-testid="mode-controls"]')).toBeVisible();
    await expect(page.locator('#mode-pill')).toBeVisible();
  });

  // ── Default Kit (Clarity / Dark) — canonical token verification ────────

  test('Clarity kit is active by default', async ({ page }) => {
    const activeTab = page.locator('.kit-tab.active');
    await expect(activeTab).toHaveText('Clarity 2026');
  });

  test('Clarity dark: primary CSS var is canonical teal #00C9A7', async ({ page }) => {
    const primary = await page.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--k-primary').trim()
    );
    expect(primary).toBe('#00C9A7');
  });

  test('Clarity dark: secondary CSS var is canonical blue #1A7FFF', async ({ page }) => {
    const secondary = await page.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--k-secondary').trim()
    );
    expect(secondary).toBe('#1A7FFF');
  });

  test('Clarity kit label shown in deck header', async ({ page }) => {
    const label = await page.locator('[data-testid="kit-label"]').textContent();
    expect(label?.trim()).toBe('Kit 00 — Clarity');
  });

  test('Clarity logo tagline is "Health, made clear."', async ({ page }) => {
    const tagline = await page.locator('[data-testid="logo-tagline"]').textContent();
    expect(tagline?.trim()).toBe('Health, made clear.');
  });

  test('Clarity palette panel renders color swatches', async ({ page }) => {
    const rows = page.locator('[data-testid="color-swatches"] .swatch-row');
    await expect(rows).toHaveCount(3);
    const swatches = page.locator('[data-testid="color-swatches"] .swatch');
    const count = await swatches.count();
    expect(count).toBeGreaterThanOrEqual(4);
  });

  test('Clarity spacing panel shows base token chips', async ({ page }) => {
    const chips = page.locator('[data-testid="token-chips"] .token-chip');
    await expect(chips).toHaveCount(3);
    const vals = await page.locator('[data-testid="token-chips"] .token-val').allTextContents();
    expect(vals).toContain('8px');   // base
    expect(vals).toContain('12px');  // gutter
    expect(vals).toContain('6px');   // radius
  });

  test('Clarity spacing scale renders 7 bars', async ({ page }) => {
    const bars = page.locator('[data-testid="spacing-scale"] .spacing-bar');
    await expect(bars).toHaveCount(7);
  });

  test('typography panel shows Clarity font name', async ({ page }) => {
    const fontName = await page.locator('[data-testid="font-name"]').textContent();
    expect(fontName?.trim()).toBe('System UI · Medical Grade');
  });

  // ── Kit Switching ───────────────────────────────────────────────────────

  test('switching to Daybreak updates kit label and primary color', async ({ page }) => {
    await page.locator('[data-kit="daybreak"]').click();
    const label = await page.locator('[data-testid="kit-label"]').textContent();
    expect(label?.trim()).toBe('Kit 02 — Daybreak');
    const primary = await page.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--k-primary').trim()
    );
    expect(primary).toBe('#60A5FA');
  });

  test('switching to Navy Pulse updates kit label and gutter token', async ({ page }) => {
    await page.locator('[data-kit="navy"]').click();
    const label = await page.locator('[data-testid="kit-label"]').textContent();
    expect(label?.trim()).toBe('Kit 03 — Navy Pulse');
    const gutter = await page.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--k-gutter').trim()
    );
    expect(gutter).toBe('10px');
    const vals = await page.locator('[data-testid="token-chips"] .token-val').allTextContents();
    expect(vals).toContain('4px');
  });

  test('switching to Vital Green applies serif font family', async ({ page }) => {
    await page.locator('[data-kit="vital"]').click();
    const sans = await page.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--k-sans').trim()
    );
    expect(sans).toContain('Georgia');
    const fontLabel = await page.locator('[data-testid="font-name"]').textContent();
    expect(fontLabel?.trim()).toBe('Georgia · Humanist Serif');
  });

  test('active tab style moves when kit changes', async ({ page }) => {
    await page.locator('[data-kit="daybreak"]').click();
    const clarityActive = await page.locator('[data-kit="clarity"]').evaluate(el => el.classList.contains('active'));
    const daybreakActive = await page.locator('[data-kit="daybreak"]').evaluate(el => el.classList.contains('active'));
    expect(clarityActive).toBe(false);
    expect(daybreakActive).toBe(true);
  });

  test('switching back to Clarity restores canonical active state', async ({ page }) => {
    await page.locator('[data-kit="eclipse"]').click();
    await page.locator('[data-kit="clarity"]').click();
    const clarityActive = await page.locator('[data-kit="clarity"]').evaluate(el => el.classList.contains('active'));
    expect(clarityActive).toBe(true);
    const primary = await page.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--k-primary').trim()
    );
    expect(primary).toBe('#00C9A7');
  });

  test('all archived kit switches update palette swatches', async ({ page }) => {
    for (const kit of ['eclipse', 'daybreak', 'navy', 'vital']) {
      await page.locator(`[data-kit="${kit}"]`).click();
      const swatches = page.locator('[data-testid="color-swatches"] .swatch');
      const count = await swatches.count();
      expect(count).toBeGreaterThanOrEqual(4);
    }
  });

  // ── Light / Dark Mode Toggle ────────────────────────────────────────────

  test('mode label shows "Dark" by default', async ({ page }) => {
    const label = await page.locator('#mode-label').textContent();
    expect(label?.trim()).toBe('Dark');
  });

  test('toggling mode switches to Light and updates primary var', async ({ page }) => {
    await page.locator('#mode-pill').click();
    const label = await page.locator('#mode-label').textContent();
    expect(label?.trim()).toBe('Light');
    const primary = await page.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--k-primary').trim()
    );
    expect(primary).toBe('#0D9488');
  });

  test('Clarity light: secondary CSS var is canonical blue #1A7FFF', async ({ page }) => {
    await page.locator('#mode-pill').click();
    const secondary = await page.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--k-secondary').trim()
    );
    expect(secondary).toBe('#1A7FFF');
  });

  test('toggling mode twice returns to dark', async ({ page }) => {
    await page.locator('#mode-pill').click();
    await page.locator('#mode-pill').click();
    const label = await page.locator('#mode-label').textContent();
    expect(label?.trim()).toBe('Dark');
    const primary = await page.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--k-primary').trim()
    );
    expect(primary).toBe('#00C9A7');
  });

  test('light mode on Daybreak applies light primary', async ({ page }) => {
    await page.locator('[data-kit="daybreak"]').click();
    await page.locator('#mode-pill').click();
    const primary = await page.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--k-primary').trim()
    );
    expect(primary).toBe('#2563EB');
  });

  test('mode toggle pill has aria-checked attribute', async ({ page }) => {
    const pill = page.locator('#mode-pill');
    const before = await pill.getAttribute('aria-checked');
    expect(before).toBe('false');
    await pill.click();
    const after = await pill.getAttribute('aria-checked');
    expect(after).toBe('true');
  });

  // ── Per-Kit Content Verification ───────────────────────────────────────

  test('each archived kit has unique tagline text', async ({ page }) => {
    const taglines: string[] = [];
    for (const kit of ['eclipse', 'daybreak', 'navy', 'vital']) {
      await page.locator(`[data-kit="${kit}"]`).click();
      const t = await page.locator('[data-testid="logo-tagline"]').textContent();
      taglines.push(t?.trim() ?? '');
    }
    const unique = new Set(taglines);
    expect(unique.size).toBe(4);
  });

  test('each archived kit has unique border-radius token', async ({ page }) => {
    const radii: string[] = [];
    for (const kit of ['eclipse', 'daybreak', 'navy', 'vital']) {
      await page.locator(`[data-kit="${kit}"]`).click();
      const r = await page.evaluate(() =>
        getComputedStyle(document.documentElement).getPropertyValue('--k-radius').trim()
      );
      radii.push(r);
    }
    const unique = new Set(radii);
    expect(unique.size).toBeGreaterThanOrEqual(3);
  });

  test('footer right text reflects active kit', async ({ page }) => {
    await page.locator('[data-kit="vital"]').click();
    const footer = await page.locator('#footer-right').textContent();
    expect(footer).toContain('Vital Green');
    expect(footer).toContain('Kit 04');
  });

  test('footer right text shows Clarity 2026 by default', async ({ page }) => {
    const footer = await page.locator('#footer-right').textContent();
    expect(footer).toContain('Clarity');
    expect(footer).toContain('Kit 00');
  });

  // ── Logo Variants Panel ─────────────────────────────────────────────────

  test('variants panel shows 3 logo placements', async ({ page }) => {
    const variants = page.locator('[data-testid="panel-variants"] .variant-box');
    await expect(variants).toHaveCount(3);
    const labels = await page.locator('[data-testid="panel-variants"] .variant-label').allTextContents();
    expect(labels).toContain('Dark');
    expect(labels).toContain('Light');
    expect(labels).toContain('Reversed');
  });
});
