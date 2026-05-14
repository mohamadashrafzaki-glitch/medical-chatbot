import { test, expect } from '@playwright/test';

test.describe('Admin Portal', () => {
  test('Admin Login and Dashboard', async ({ page }) => {
    await page.goto('/');

    // Using admin.ops@medime-test.com from test_accounts.txt
    await page.fill('input[type="email"]', 'admin.ops@medime-test.com');
    await page.fill('input[type="password"]', 'MediMe@Test2024!');
    await page.click('#login-btn');

    await expect(page).toHaveURL(/.*admin\.html/);
    await expect(page.locator('h1')).toContainText('Admin Dashboard');

    // Verify system logs are visible
    await expect(page.locator('#system-logs')).toBeVisible();
  });
});
