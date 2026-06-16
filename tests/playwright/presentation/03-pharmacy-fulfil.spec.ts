import { test, expect } from '@playwright/test';
import { PROVIDER_URL } from '../playwright.config';
import { glideClick, dwell, portalLogin } from '../helpers/glide';
import { api, login, ACCOUNTS, findPharmacyId, placePharmacyOrder } from './_journey';

/**
 * CLIP 3 — Pharmacy fulfils a refill order.
 * Seeds a pending order to the pharmacy via API (patient places order), then
 * films the pharmacy portal advancing it: Process -> Mark Delivered.
 */
test('pharmacy — fulfil refill order', async ({ page }) => {
  // ---- Seed: patient places an order with the medcare pharmacy ----
  const ctx = await api();
  const patient = await login(ctx, ACCOUNTS.patient.email, ACCOUNTS.patient.password);
  const pharmTok = await login(ctx, ACCOUNTS.pharmacy.email, ACCOUNTS.pharmacy.password);
  const pharmacyId = await findPharmacyId(ctx, pharmTok, 'medcare');
  await placePharmacyOrder(ctx, patient, pharmacyId);
  await ctx.dispose();

  // ---- Film: pharmacy logs in (on camera) and fulfils the order ----
  await portalLogin(page, PROVIDER_URL, ACCOUNTS.pharmacy.email, ACCOUNTS.pharmacy.password, /pharmacy\.html/);

  // Orders tab
  await glideClick(page, page.locator('[data-tab="orders"]'));
  await dwell(page, 1500);

  // Process the pending order
  const processBtn = page.locator('button[data-action="fulfill"][data-status="processing"]').first();
  await expect(processBtn).toBeVisible({ timeout: 15_000 });
  await glideClick(page, processBtn);
  await dwell(page, 2000);

  // Mark it delivered
  const deliverBtn = page.locator('button[data-action="fulfill"][data-status="delivered"]').first();
  await expect(deliverBtn).toBeVisible({ timeout: 15_000 });
  await glideClick(page, deliverBtn);
  await dwell(page, 3000);
});
