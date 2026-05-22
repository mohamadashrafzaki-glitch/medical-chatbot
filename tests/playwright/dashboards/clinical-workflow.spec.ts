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

// ─── POST-VISIT DISPATCHER MODAL ─────────────────────────────────────────────

test.describe('Post-visit dispatcher modal (doctor)', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('Complete Visit button opens dispatcher modal', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await page.locator('[data-tab="appointments"]').first().click();
    await page.waitForLoadState('networkidle');

    const completeBtn = page.locator('button:has-text("Complete Visit"), button[onclick*="complete"]').first();
    const hasBtns = await completeBtn.count();
    if (hasBtns === 0) {
      test.skip(); // No confirmed appointments in test account — skip gracefully
      return;
    }

    await completeBtn.click();

    // Modal must appear — accept any of the known selector patterns
    const modal = page.locator('#complete-visit-modal, [id*="complete-visit"], dialog:visible').first();
    await expect(modal).toBeVisible({ timeout: 8_000 });
  });

  test('Dispatcher modal contains diagnosis, notes, and nextAction fields', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await page.locator('[data-tab="appointments"]').first().click();
    await page.waitForLoadState('networkidle');

    const completeBtn = page.locator('button:has-text("Complete Visit"), button[onclick*="complete"]').first();
    if (await completeBtn.count() === 0) { test.skip(); return; }

    await completeBtn.click();
    const modal = page.locator('#complete-visit-modal, [id*="complete-visit"], dialog:visible').first();
    await expect(modal).toBeVisible({ timeout: 8_000 });

    // Required form fields per post-visit dispatcher payload spec
    await expect(modal.locator('textarea[id*="diagnosis"], input[id*="diagnosis"], [name="diagnosis"]').first()).toBeAttached({ timeout: 5_000 });
    await expect(modal.locator('textarea[id*="notes"], input[id*="notes"], [name="notes"]').first()).toBeAttached({ timeout: 5_000 });
    await expect(modal.locator('select[id*="action"], input[name="nextAction"], [id*="next-action"]').first()).toBeAttached({ timeout: 5_000 });
  });

  test('Selecting "lab" nextAction reveals test/labType fields', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await page.locator('[data-tab="appointments"]').first().click();
    await page.waitForLoadState('networkidle');

    const completeBtn = page.locator('button:has-text("Complete Visit"), button[onclick*="complete"]').first();
    if (await completeBtn.count() === 0) { test.skip(); return; }

    await completeBtn.click();
    const modal = page.locator('#complete-visit-modal, [id*="complete-visit"], dialog:visible').first();
    await expect(modal).toBeVisible({ timeout: 8_000 });

    const actionSelect = modal.locator('select[id*="action"], [id*="next-action"]').first();
    if (await actionSelect.count() === 0) { test.skip(); return; }

    await actionSelect.selectOption('lab');

    // Lab-specific fields must become visible
    const labFields = modal.locator('[id*="tests"], [id*="lab-type"], [name="tests"], [name="labType"]').first();
    await expect(labFields).toBeVisible({ timeout: 5_000 });
  });

  test('Dispatcher modal can be cancelled without side effects', async ({ page }) => {
    await loginDashboard(page, 'doctor', 'doctor.html');
    await page.locator('[data-tab="appointments"]').first().click();
    await page.waitForLoadState('networkidle');

    const completeBtn = page.locator('button:has-text("Complete Visit"), button[onclick*="complete"]').first();
    if (await completeBtn.count() === 0) { test.skip(); return; }

    await completeBtn.click();
    const modal = page.locator('#complete-visit-modal, [id*="complete-visit"], dialog:visible').first();
    await expect(modal).toBeVisible({ timeout: 8_000 });

    // Cancel / close
    const cancelBtn = modal.locator('button:has-text("Cancel"), button[data-dismiss], .btn-secondary').first();
    if (await cancelBtn.count() > 0) {
      await cancelBtn.click();
    } else {
      await page.keyboard.press('Escape');
    }

    await expect(modal).not.toBeVisible({ timeout: 5_000 });
    // Appointments tab must still be visible — no navigation occurred
    await expect(page.locator('#tab-appointments, [id*="appointments"]').first()).toBeVisible();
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

    // Table or empty-state message — either is acceptable
    const tableOrEmpty = page.locator(
      '#referrals-table, [id*="referral"] table, table, [id*="referral"] td',
    ).first();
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

    const fileInput = page.locator('input[type="file"]').first();
    await expect(fileInput).toBeAttached({ timeout: 10_000 });

    // Verify it accepts the expected MIME types (PDF / image)
    const accept = await fileInput.getAttribute('accept');
    if (accept) {
      // Should accept PDF or image types for diagnostic reports
      expect(accept).toMatch(/pdf|image|\*/i);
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

    const pendingRows = page.locator('[id*="referral"] tr, #referrals-table tr').filter({ hasNotText: 'No referrals' });
    const rowCount = await pendingRows.count();
    if (rowCount === 0) {
      // No pending referrals in test account — verify empty-state is rendered cleanly
      const emptyMsg = page.locator('td:has-text("No"), p:has-text("No referrals"), .empty-state').first();
      await expect(emptyMsg).toBeVisible({ timeout: 5_000 });
      return;
    }

    // With referrals present, an upload trigger (button or file input) must exist per row
    const uploadTrigger = page
      .locator('button:has-text("Upload"), button[onclick*="upload"], label[for*="file"]')
      .first();
    await expect(uploadTrigger).toBeVisible({ timeout: 5_000 });
  });
});
