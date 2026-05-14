import { test, expect } from '@playwright/test';

test.describe('Flutter Patient App', () => {
  test('Patient Login and AI DoctorBot', async ({ page }) => {
    // Note: This assumes the Flutter app is running in a web context
    await page.goto('/');

    // Wait for Flutter to load (Canvas/HTML elements)
    // We use data-testid or aria-labels if semantics are enabled
    await page.waitForSelector('flt-semantics-placeholder', { state: 'hidden', timeout: 30000 });

    // Login using alice.johnson@medime-test.com
    // In Flutter Web with HTML renderer, fields often have 'aria-label'
    await page.getByLabel('Email').fill('alice.johnson@medime-test.com');
    await page.getByLabel('Password').fill('Alice@12345');
    await page.getByLabel('Sign in').click();

    // Check for "Welcome, Alice" or similar indicator
    await expect(page.getByText('Welcome, Alice')).toBeVisible({ timeout: 15000 });

    // Open DoctorBot
    await page.getByLabel('DoctorBot').click();
    await expect(page.getByText('Hello! I am your MediMe AI assistant')).toBeVisible();
  });
});
