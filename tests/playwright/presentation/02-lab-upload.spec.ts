import { test, expect } from '@playwright/test';
import * as path from 'path';
import { PROVIDER_URL } from '../playwright.config';
import { glideClick, glideType, dwell, portalLogin } from '../helpers/glide';
import {
  api, login, ACCOUNTS, findCardiologyDoctorId, bookAppointment,
  completeVisitWithReferral, findLabId, confirmAppointment,
} from './_journey';

/**
 * CLIP 2 — Lab uploads a referral result.
 * Seeds a referral assigned to the lab via API (patient books -> doctor completes
 * visit with a lab referral), then films the lab portal upload flow.
 */
test('lab — upload referral result', async ({ page }) => {
  // ---- Seed: referral assigned to the quicktest lab ----
  const ctx = await api();
  const patient = await login(ctx, ACCOUNTS.patient.email, ACCOUNTS.patient.password);
  const doctor = await login(ctx, ACCOUNTS.doctor.email, ACCOUNTS.doctor.password);
  const labTok = await login(ctx, ACCOUNTS.lab.email, ACCOUNTS.lab.password);
  const doctorId = await findCardiologyDoctorId(ctx, doctor);
  const labId = await findLabId(ctx, labTok, 'precision');
  const apptId = await bookAppointment(ctx, patient, doctorId);
  await confirmAppointment(ctx, doctor, apptId); // pending -> confirmed before complete-visit
  await completeVisitWithReferral(ctx, doctor, apptId, labId);
  await ctx.dispose();

  // ---- Film: lab logs in (on camera) and uploads the result ----
  await portalLogin(page, PROVIDER_URL, ACCOUNTS.lab.email, ACCOUNTS.lab.password, /lab\.html/);

  // Doctor Referrals tab
  await glideClick(page, page.locator('[data-tab="referrals"]'));
  await dwell(page, 1500);

  // Open Upload Result on the freshest pending referral
  const uploadBtn = page.locator('button[data-action="upload-referral"]').first();
  await expect(uploadBtn).toBeVisible({ timeout: 15_000 });
  await glideClick(page, uploadBtn);
  await expect(page.locator('#ref-upload-modal')).toHaveClass(/show/, { timeout: 10_000 });
  await dwell(page, 1000);

  // Attach the result file (hidden input behind the drop zone)
  await page.locator('#ref-file-input').setInputFiles(path.resolve(__dirname, 'assets/lab-result.pdf'));
  await dwell(page, 1200);

  // Notes + upload
  await glideType(page, page.locator('#ref-upload-notes'), 'ECG normal sinus rhythm. No acute changes. Full report attached.');
  await dwell(page, 600);
  await glideClick(page, page.locator('#ref-upload-btn'));
  await dwell(page, 3000);
});
