/**
 * Clinical Workflow E2E Tests
 *
 * Covers the post-visit dispatcher modal (doctor) and referral result upload
 * (lab) — two high-value flows not fully exercised in the focused dashboard
 * smoke tests or the 9-step journey (which requires pre-seeded state).
 *
 * These tests are self-contained: each uses loginViaApi + seedSession and
 * verifies UI state only (no destructive API side-effects requiring cleanup).
 *
 * Selectors mirror the DEPLOYED dashboards (source of truth):
 *   - Doctor appointments render a per-row "Complete" button
 *     (data-action="complete", onclick=openCompleteVisitModal) which opens
 *     #complete-visit-modal. The modal is a .modal-overlay toggled OPEN via the
 *     `.show` class (opacity-based; not display/[open]). Next Action is a group
 *     of checkboxes (#cv-cb-none|followup|lab|medication); checking #cv-cb-lab
 *     reveals #cv-lab-section (referral type select + tests input).
 *   - Lab "Doctor Referrals" tab (data-tab="referrals") renders
 *     #referrals-pending-tbody; pending rows expose a
 *     button[data-action="upload-referral"] labelled "Upload". Empty state text
 *     is "No doctor referrals yet."
 *
 * NOTE on visibility: .modal-overlay hides via opacity:0 (NOT display:none), and
 * Playwright treats opacity:0 as "visible". So open/close state is asserted via
 * the `.show` class — the dashboard's real open-state signal.
 *
 * Required env vars:
 *   TEST_DOCTOR_EMAIL, TEST_DOCTOR_PASSWORD (or TEST_PASSWORD)
 *   TEST_LAB_EMAIL,    TEST_LAB_PASSWORD    (or TEST_PASSWORD)
 */
import { test, expect, Page } from '@playwright/test';
import { PROVIDER_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

async function loginDashboard(page: Page, role: string, dashPath: string) {
  const { email, password } = getCredentials(role);
  const session = await loginViaApi(email, password);
  await seedSession(page, PROVIDER_URL, session);
  await page.goto(`${PROVIDER_URL}/dashboard/${dashPath}`, { waitUntil: 'domcontentloaded' });
  await page.waitForLoadState('networkidle', { timeout: 20_000 });
}

// The per-appointment trigger that opens the dispatcher modal. The deployed
// dashboard tags it with data-action="complete" (doctor-dashboard.js:218).
// We match ONLY that attribute — a bare button:has-text("Complete") would also
// substring-match the hidden modal submit button "Complete Visit"
// (doctor.html:380, inside #complete-visit-modal, opacity:0/no .show), and
// clicking that hidden button times out.
const COMPLETE_BTN = 'button[data-action="complete"]';

// ─── POST-VISIT DISPATCHER MODAL ─────────────────────────────────────────────

test.describe('Post-visit dispatcher modal (doctor)', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('Complete Visit button opens dispatcher modal', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await page.locator('[data-tab="appointments"]').first().click();
    await page.waitForLoadState('networkidle');

    const completeBtn = page.locator(COMPLETE_BTN).first();
    const hasBtns = await completeBtn.count();
    if (hasBtns === 0) {
      test.skip(); // No confirmed appointments in test account — skip gracefully
      return;
    }

    await completeBtn.click();

    // Modal opens by gaining the `.show` class (real open-state signal —
    // opacity:0 hidden state still reads as "visible" to Playwright).
    const modal = page.locator('#complete-visit-modal');
    await expect(modal).toHaveClass(/\bshow\b/, { timeout: 8_000 });
    await expect(modal).toBeVisible();
  });

  test('Dispatcher modal contains diagnosis, notes, and nextAction fields', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await page.locator('[data-tab="appointments"]').first().click();
    await page.waitForLoadState('networkidle');

    const completeBtn = page.locator(COMPLETE_BTN).first();
    if (await completeBtn.count() === 0) { test.skip(); return; }

    await completeBtn.click();
    const modal = page.locator('#complete-visit-modal');
    await expect(modal).toHaveClass(/\bshow\b/, { timeout: 8_000 });

    // Required form fields per post-visit dispatcher payload spec.
    // diagnosis=#cv-diagnosis, notes=#cv-notes (textareas); nextAction is a
    // checkbox group (#cv-cb-none|followup|lab|medication).
    await expect(modal.locator('#cv-diagnosis, textarea[id*="diagnosis"], [name="diagnosis"]').first()).toBeAttached({ timeout: 5_000 });
    await expect(modal.locator('#cv-notes, textarea[id*="notes"], [name="notes"]').first()).toBeAttached({ timeout: 5_000 });
    await expect(modal.locator('#cv-cb-lab, input[id^="cv-cb-"], input[name="nextAction"]').first()).toBeAttached({ timeout: 5_000 });
  });

  test('Selecting "lab" nextAction reveals test/labType fields', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await page.locator('[data-tab="appointments"]').first().click();
    await page.waitForLoadState('networkidle');

    const completeBtn = page.locator(COMPLETE_BTN).first();
    if (await completeBtn.count() === 0) { test.skip(); return; }

    await completeBtn.click();
    const modal = page.locator('#complete-visit-modal');
    await expect(modal).toHaveClass(/\bshow\b/, { timeout: 8_000 });

    // Next Action is a checkbox group, not a <select>. Checking the lab option
    // reveals #cv-lab-section (display:block) with referral type + tests fields.
    const labCheckbox = modal.locator('#cv-cb-lab').first();
    if (await labCheckbox.count() === 0) { test.skip(); return; }

    await labCheckbox.check();

    // Lab-specific section must become visible (display-driven, honest visibility),
    // and it must contain the referral type select + tests input.
    const labSection = modal.locator('#cv-lab-section');
    await expect(labSection).toBeVisible({ timeout: 5_000 });
    await expect(labSection.locator('select.cv-ref-type, .cv-ref-tests').first()).toBeVisible({ timeout: 5_000 });
  });

  test('Dispatcher modal can be cancelled without side effects', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await page.locator('[data-tab="appointments"]').first().click();
    await page.waitForLoadState('networkidle');

    const completeBtn = page.locator(COMPLETE_BTN).first();
    if (await completeBtn.count() === 0) { test.skip(); return; }

    await completeBtn.click();
    const modal = page.locator('#complete-visit-modal');
    await expect(modal).toHaveClass(/\bshow\b/, { timeout: 8_000 });

    // Cancel / close — the footer Cancel button calls hideCompleteVisitModal()
    // (doctor.html:379, `<button class="btn btn-outline" onclick="hideCompleteVisitModal()">Cancel</button>`).
    // Match it by VISIBLE text only: a bare `.btn-outline` fallback would also
    // grab #cv-add-referral-btn ("+ Add Referral"), which lives inside the
    // display:none #cv-lab-section and precedes Cancel in DOM order — clicking
    // that hidden control times out. getByRole(name:"Cancel") is exact + visible.
    const cancelBtn = modal.getByRole('button', { name: 'Cancel' });
    if (await cancelBtn.count() > 0) {
      await cancelBtn.click();
    } else {
      await page.keyboard.press('Escape');
    }

    // Closing removes the `.show` class (the real closed-state signal —
    // opacity:0 alone still reads as visible to Playwright).
    await expect(modal).not.toHaveClass(/\bshow\b/, { timeout: 5_000 });
    // Appointments tab must still be visible — no navigation occurred.
    await expect(page.locator('#tab-appointments').first()).toBeVisible();
  });
});

// ─── LAB REFERRAL UPLOAD FLOW ────────────────────────────────────────────────

test.describe('Referral result upload (lab)', () => {
  test.skip(!process.env.TEST_LAB_EMAIL, 'TEST_LAB_EMAIL not set');

  test('Doctor Referrals tab loads and shows referrals table', async ({ page }) => {
    await loginDashboard(page, 'lab', 'lab.html');

    const referralsTab = page
      .locator('[data-tab="referrals"], .tab:has-text("Referrals"), .nav-item:has-text("Referrals")')
      .first();
    if (await referralsTab.count() === 0) { test.skip(); return; }
    await referralsTab.click();
    await page.waitForLoadState('networkidle');

    // The "Doctor Referrals" section renders #referrals-pending-tbody (rows,
    // empty-state, or loading) — any populated cell is acceptable.
    const tableOrEmpty = page.locator('#referrals-pending-tbody td').first();
    await expect(tableOrEmpty).toBeVisible({ timeout: 10_000 });
  });

  test('File input for result upload is present and accepts files', async ({ page }) => {
    await loginDashboard(page, 'lab', 'lab.html');

    const referralsTab = page
      .locator('[data-tab="referrals"], .tab:has-text("Referrals"), .nav-item:has-text("Referrals")')
      .first();
    if (await referralsTab.count() > 0) {
      await referralsTab.click();
      await page.waitForLoadState('networkidle');
    }

    // The referral upload file input lives in #ref-upload-modal (#ref-file-input);
    // it is in the DOM regardless of pending rows.
    const fileInput = page.locator('#ref-file-input, input[type="file"]').first();
    await expect(fileInput).toBeAttached({ timeout: 10_000 });

    // Verify it accepts the expected MIME types (PDF / image).
    const accept = await fileInput.getAttribute('accept');
    if (accept) {
      // Should accept PDF or image types for diagnostic reports.
      expect(accept).toMatch(/pdf|jpe?g|png|image|\*/i);
    }
  });

  test('Upload button is present alongside referral rows', async ({ page }) => {
    await loginDashboard(page, 'lab', 'lab.html');

    const referralsTab = page
      .locator('[data-tab="referrals"], .tab:has-text("Referrals"), .nav-item:has-text("Referrals")')
      .first();
    if (await referralsTab.count() > 0) {
      await referralsTab.click();
      await page.waitForLoadState('networkidle');
    }

    // Pending referral rows expose a per-row Upload trigger
    // (button[data-action="upload-referral"], lab-dashboard.js:565). Match ONLY
    // that attribute — a bare button:has-text("Upload") would also substring-match
    // the hidden modal submit button "Upload Result" (lab.html:273, inside
    // #ref-upload-modal, opacity:0/no .show), which is never a visible per-row CTA.
    const uploadTrigger = page
      .locator('button[data-action="upload-referral"]')
      .first();
    const uploadCount = await uploadTrigger.count();

    if (uploadCount === 0) {
      // No pending referrals in test account — the table must still render a
      // clean state (empty-state text "No doctor referrals yet." or a row).
      const stateCell = page.locator('#referrals-pending-tbody td').first();
      await expect(stateCell).toBeVisible({ timeout: 5_000 });
      return;
    }

    // With at least one pending referral, the upload trigger must be visible.
    await expect(uploadTrigger).toBeVisible({ timeout: 5_000 });
  });
});
