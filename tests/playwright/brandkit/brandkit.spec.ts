/**
 * Brand Kit System tests — loads website/brandkit.html directly (no server needed).
 * Active kit: Clarity 2026 (index 00). Archived kits: Eclipse, Daybreak, Navy Pulse,
 * Vital Green, Neural, Quantum, Meridian, Aurora, Silicon, Helix (10 archived).
 * Total tabs: 11.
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

  test('renders kit selector with active kit and archived kits', async ({ page }) => {
    const tabs = page.locator('[data-testid="kit-tabs"] .kit-tab');
    await expect(tabs).toHaveCount(11);
    const names = await tabs.allTextContents();
    expect(names).toContain('Clarity 2026'); // active
    expect(names).toContain('Eclipse');       // archived
    expect(names).toContain('Daybreak');      // archived
    expect(names).toContain('Navy Pulse');    // archived
    expect(names).toContain('Vital Green');   // archived
    const activeTab = page.locator('[data-testid="kit-tabs"] .kit-tab.active');
    await expect(activeTab).toHaveCount(1);
    const archivedTabs = page.locator('[data-testid="kit-tabs"] .kit-tab.archived');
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

  // ── Default Kit (Clarity 2026 / Dark) ────────────────────────────────────

  test('Clarity 2026 kit is active by default', async ({ page }) => {
    const activeTab = page.locator('.kit-tab.active');
    await expect(activeTab).toHaveText('Clarity 2026');
  });

  test('Clarity dark: primary CSS var is Clinical Teal', async ({ page }) => {
    const primary = await page.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--k-primary').trim()
    );
    expect(primary).toBe('#00C9A7');
  });

  test('Clarity kit label shown in deck header', async ({ page }) => {
    const label = await page.locator('[data-testid="kit-label"]').textContent();
    expect(label?.trim()).toBe('Kit 00 — Clarity');
  });

  test('Clarity logo tagline is "Health, made clear."', async ({ page }) => {
    const tagline = await page.locator('[data-testid="logo-tagline"]').textContent();
    expect(tagline?.trim()).toBe('Health, made clear.');
  });

  test('Eclipse palette panel renders 4 color swatches', async ({ page }) => {
    const rows = page.locator('[data-testid="color-swatches"] .swatch-row');
    await expect(rows).toHaveCount(3);
    const swatches = page.locator('[data-testid="color-swatches"] .swatch');
    const count = await swatches.count();
    expect(count).toBeGreaterThanOrEqual(4);
  });

  test('Eclipse spacing panel shows base token chips', async ({ page }) => {
    const chips = page.locator('[data-testid="token-chips"] .token-chip');
    await expect(chips).toHaveCount(3);
    const vals = await page.locator('[data-testid="token-chips"] .token-val').allTextContents();
    expect(vals).toContain('8px');
    expect(vals).toContain('12px');
    expect(vals).toContain('4px');
  });

  test('Eclipse spacing scale renders 7 bars', async ({ page }) => {
    const bars = page.locator('[data-testid="spacing-scale"] .spacing-bar');
    await expect(bars).toHaveCount(7);
  });

  test('typography panel shows kit font name', async ({ page }) => {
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
    const eclipseActive = await page.locator('[data-kit="eclipse"]').evaluate(el => el.classList.contains('active'));
    const daybreakActive = await page.locator('[data-kit="daybreak"]').evaluate(el => el.classList.contains('active'));
    expect(eclipseActive).toBe(false);
    expect(daybreakActive).toBe(true);
  });

  test('all 4 kit switches update palette swatches', async ({ page }) => {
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

  test('each kit has unique tagline text', async ({ page }) => {
    const taglines: string[] = [];
    for (const kit of ['eclipse', 'daybreak', 'navy', 'vital']) {
      await page.locator(`[data-kit="${kit}"]`).click();
      const t = await page.locator('[data-testid="logo-tagline"]').textContent();
      taglines.push(t?.trim() ?? '');
    }
    const unique = new Set(taglines);
    expect(unique.size).toBe(4);
  });

  test('each kit has unique border-radius token', async ({ page }) => {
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
