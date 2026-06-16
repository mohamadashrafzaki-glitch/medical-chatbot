import { test, expect } from '@playwright/test';
import { PROVIDER_URL } from '../playwright.config';
import { glideClick, glideType, dwell, portalLogin } from '../helpers/glide';
import { api, login, ACCOUNTS, findCardiologyDoctorId, bookAppointment, confirmAppointment } from './_journey';

/**
 * CLIP 1 — Doctor completes a visit (diagnosis + multi-referral: lab + X-ray).
 * Seeds a real pending appointment via API, then films the doctor portal flow.
 */
test('doctor — complete visit with lab + x-ray referral', async ({ page }) => {
  // ---- Seed: patient books with the cardiology doctor ----
  const ctx = await api();
  const patient = await login(ctx, ACCOUNTS.patient.email, ACCOUNTS.patient.password);
  const doctorTok = await login(ctx, ACCOUNTS.doctor.email, ACCOUNTS.doctor.password);
  const doctorId = await findCardiologyDoctorId(ctx, doctorTok);
  const apptId = await bookAppointment(ctx, patient, doctorId);
  await confirmAppointment(ctx, doctorTok, apptId); // pending -> confirmed (Complete needs confirmed)
  await ctx.dispose();

  // ---- Film: doctor logs in (on camera) and completes the visit ----
  await portalLogin(page, PROVIDER_URL, ACCOUNTS.doctor.email, ACCOUNTS.doctor.password, /doctor\.html/);

  // Appointments tab
  await glideClick(page, page.locator('[data-tab="appointments"]'));
  await dwell(page, 1500);

  // Open Complete Visit on the freshest confirmed appointment row.
  // Row action button is text "Complete" with data-action="complete".
  const completeBtn = page.locator('button[data-action="complete"]').first();
  await expect(completeBtn).toBeVisible({ timeout: 15_000 });
  await glideClick(page, completeBtn);
  await expect(page.locator('#complete-visit-modal')).toHaveClass(/show/, { timeout: 10_000 });
  await dwell(page, 1000);

  // Diagnosis + notes
  await glideType(page, page.locator('#cv-diagnosis'), 'Stable angina, suspected.');
  await glideType(page, page.locator('#cv-notes'), 'ECG borderline; exertional chest pain. Cardiac workup ordered.');

  // Next action: Lab / X-Ray Referral
  await glideClick(page, page.locator('#cv-opt-lab'));
  await expect(page.locator('#cv-lab-section')).toBeVisible();
  await dwell(page, 800);

  // Referral 1 — lab tests (first row auto-rendered)
  const row1 = page.locator('#cv-referrals .cv-ref-row').first();
  await row1.locator('.cv-ref-type').selectOption('lab').catch(() => {});
  await glideType(page, row1.locator('.cv-ref-tests'), 'ECG, Lipid Panel, Troponin');

  // Referral 2 — X-ray (multi-referral feature)
  await glideClick(page, page.locator('#cv-add-referral-btn'));
  await dwell(page, 600);
  const row2 = page.locator('#cv-referrals .cv-ref-row').nth(1);
  await row2.locator('.cv-ref-type').selectOption('xray').catch(() => {});
  await glideType(page, row2.locator('.cv-ref-tests'), 'Chest X-Ray (PA + lateral)');
  await dwell(page, 1000);

  // Submit
  await glideClick(page, page.locator('#cv-submit-btn'));
  await dwell(page, 3000); // hold on the success state for the camera
});
