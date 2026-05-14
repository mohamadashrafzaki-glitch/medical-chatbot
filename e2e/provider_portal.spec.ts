import { test, expect } from '@playwright/test';

test.describe('Provider Portal', () => {
  test('Doctor Login Flow', async ({ page }) => {
    await page.goto('/login.html');

    // Using dr.adam.smith@medime-test.com from test_accounts.txt
    await page.fill('input[type="email"]', 'dr.adam.smith@medime-test.com');
    await page.fill('input[type="password"]', 'MediMe@Test2024!');
    await page.click('#login-btn');

    // Wait for navigation to dashboard
    await expect(page).toHaveURL(/.*doctor\.html/);
    await expect(page.locator('h1')).toContainText('Doctor Dashboard');
  });

  test('Pharmacy Login Flow', async ({ page }) => {
    await page.goto('/login.html');

    // Using metro.pharmacy@medime-test.com
    await page.fill('input[type="email"]', 'metro.pharmacy@medime-test.com');
    await page.fill('input[type="password"]', 'MediMe@Test2024!');
    await page.click('#login-btn');

    await expect(page).toHaveURL(/.*pharmacy\.html/);
    await expect(page.locator('h1')).toContainText('Pharmacy Dashboard');
  });
});
