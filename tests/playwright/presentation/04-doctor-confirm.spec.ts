import { test, expect } from '@playwright/test';
import { PROVIDER_URL } from '../playwright.config';
import { glideClick, glideType, dwell } from '../helpers/glide';
import { api, login, ACCOUNTS, findCardiologyDoctorId, bookAppointment } from './_journey';

/**
 * SEGMENT 04 — Doctor confirms a pending appointment (provider portal).
 *
 * On-camera visible-typed login (NOT seedSession): the doctor signs in on the
 * real provider.medime.dev login screen, opens Appointments, and confirms the
 * pending appointment the patient booked in Segment 03 (pending → confirmed).
 *
 * Run: npx playwright test presentation/04-doctor-confirm.spec.ts --project=presentation
 */
test('seg04 — doctor confirms pending appointment', async ({ page }) => {
  // ---- Seed a real pending appointment via API (state only, not filmed) ----
  const ctx = await api();
  const patient = await login(ctx, ACCOUNTS.patient.email, ACCOUNTS.patient.password);
  const doctorTok = await login(ctx, ACCOUNTS.doctor.email, ACCOUNTS.doctor.password);
  const doctorId = await findCardiologyDoctorId(ctx, doctorTok);
  await bookAppointment(ctx, patient, doctorId);
  await ctx.dispose();

  // ---- Film: visible-typed login on the real provider login screen ----
  await page.goto(`${PROVIDER_URL}/login.html`, { waitUntil: 'domcontentloaded' });
  await page.waitForLoadState('networkidle').catch(() => {});
  await dwell(page, 1200);

  await glideType(page, page.locator('#email'), ACCOUNTS.doctor.email);
  await glideType(page, page.locator('#password'), ACCOUNTS.doctor.password);
  await dwell(page, 600);
  await glideClick(page, page.locator('#login-btn'));

  // Redirect to the doctor dashboard.
  await page.waitForURL(/doctor\.html/, { timeout: 30_000 }).catch(() => {});
  await page.waitForLoadState('networkidle').catch(() => {});
  await dwell(page, 1800);

  // ---- Appointments tab ----
  await glideClick(page, page.locator('[data-tab="appointments"]'));
  await dwell(page, 1500);

  // ---- Confirm the freshest pending appointment ----
  const confirmBtn = page.locator('button[data-action="confirm"]').first();
  await expect(confirmBtn).toBeVisible({ timeout: 15_000 });
  await glideClick(page, confirmBtn);
  await dwell(page, 2500); // hold on the "Appointment confirmed" toast for camera

  // Switch to the Confirmed sub-tab to show the appointment landed there.
  const confirmedTab = page.locator('.tab[data-status="confirmed"]');
  if (await confirmedTab.count()) {
    await glideClick(page, confirmedTab.first());
    await dwell(page, 1500);
    await expect(page.locator('button[data-action="complete"]').first())
      .toBeVisible({ timeout: 15_000 });
  }
  await dwell(page, 2000);
});
