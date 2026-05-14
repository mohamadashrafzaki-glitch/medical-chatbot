const { test, expect } = require('@playwright/test');

// Run this test against the local web container (Port 3001)
const BASE_URL = 'http://localhost:3001';

test.describe('MediMe Authentication Flows', () => {
  
  test('Hospital Admin successfully logs in and redirects', async ({ page }) => {
    // 1. Navigate to the login page
    await page.goto(`${BASE_URL}/login.html`);

    // 2. Fill out the authentication form
    // Playwright uses locators to find elements by ID, placeholder, or text
    await page.fill('input[name="email"]', 'admin@hospital.com');
    await page.fill('input[name="password"]', 'SecurePass123!');

    // 3. Click the login button and wait for the API response
    await Promise.all([
      page.waitForNavigation(), // Wait for the redirect after successful login
      page.click('button[type="submit"]')
    ]);

    // 4. Assertions: Verify the URL and UI state
    // Check that RBAC sent us to the correct dashboard
    await expect(page).toHaveURL(`${BASE_URL}/dashboard/hospital.html`);
    
    // Verify a specific element loaded on the dashboard
    const welcomeMessage = page.locator('h1.welcome-text');
    await expect(welcomeMessage).toContainText('Hospital Dashboard');
  });

});