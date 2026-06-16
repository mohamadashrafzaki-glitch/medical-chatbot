import { Locator, Page } from '@playwright/test';

/**
 * Cinematic mouse helpers for presentation/demo videos.
 *
 * Playwright's default mouse "teleports" instantly between targets, which looks
 * robotic on a recorded video. These helpers move the cursor in smooth, eased
 * steps so the footage reads as a human surfing the platform.
 */

const DEFAULT_STEPS = 28;
const DEFAULT_SETTLE_MS = 350;

// Track the virtual cursor position across moves (Playwright has no getter).
let _cursorX = 0;
let _cursorY = 0;

function easeInOutCubic(t: number): number {
  return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
}

/** Smoothly glide the cursor to an absolute viewport coordinate. */
export async function glideTo(
  page: Page,
  x: number,
  y: number,
  steps = DEFAULT_STEPS,
): Promise<void> {
  const startX = _cursorX;
  const startY = _cursorY;
  for (let i = 1; i <= steps; i++) {
    const t = easeInOutCubic(i / steps);
    const nx = startX + (x - startX) * t;
    const ny = startY + (y - startY) * t;
    await page.mouse.move(nx, ny);
    await page.waitForTimeout(8);
  }
  _cursorX = x;
  _cursorY = y;
}

/** Glide to the center of a locator, then click it. */
export async function glideClick(
  page: Page,
  target: Locator,
  settleMs = DEFAULT_SETTLE_MS,
): Promise<void> {
  await target.scrollIntoViewIfNeeded();
  const box = await target.boundingBox();
  if (!box) throw new Error('glideClick: target has no bounding box (not visible)');
  const cx = box.x + box.width / 2;
  const cy = box.y + box.height / 2;
  await glideTo(page, cx, cy);
  await page.waitForTimeout(settleMs);
  await target.click();
  await page.waitForTimeout(settleMs);
}

/** Glide to a field, click, then type at a human, readable pace. */
export async function glideType(
  page: Page,
  target: Locator,
  text: string,
  delayMs = 60,
): Promise<void> {
  await glideClick(page, target);
  await target.pressSequentially(text, { delay: delayMs });
  await page.waitForTimeout(DEFAULT_SETTLE_MS);
}

/** Pause on a section so viewers can read it (use between major steps). */
export async function dwell(page: Page, ms = 1200): Promise<void> {
  await page.waitForTimeout(ms);
}

/**
 * On-camera visible-typed login on the real portal login screen
 * (#email / #password / #login-btn), then wait for the dashboard.
 */
export async function portalLogin(
  page: Page,
  baseUrl: string,
  email: string,
  password: string,
  expectUrl: RegExp,
): Promise<void> {
  await page.goto(`${baseUrl}/login.html`, { waitUntil: 'domcontentloaded' });
  await page.waitForLoadState('networkidle').catch(() => {});
  await dwell(page, 1000);
  await glideType(page, page.locator('#email'), email);
  await glideType(page, page.locator('#password'), password);
  await dwell(page, 500);
  await glideClick(page, page.locator('#login-btn'));
  await page.waitForURL(expectUrl, { timeout: 30_000 }).catch(() => {});
  await page.waitForLoadState('networkidle').catch(() => {});
  await dwell(page, 1500);
}
