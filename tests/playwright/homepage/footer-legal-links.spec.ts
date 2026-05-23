/**
 * Footer legal links verification.
 * Reads index.html directly and verifies all six legal links are present.
 * Uses page.route to block external requests (fonts, CDN) so setContent
 * does not time out in offline CI environments.
 */
import { test, expect } from '@playwright/test';
import * as fs from 'fs';
import * as path from 'path';

const indexHtml = path.resolve(__dirname, '../../../website/index.html');
const footerPartialHtml = path.resolve(__dirname, '../../../website/partials/footer-index.html');

const LEGAL_LINKS = [
  { href: '/privacy',    label: 'Privacy Policy' },
  { href: '/terms',      label: 'Terms of Service' },
  { href: '/cookies',    label: 'Cookie Policy' },
  { href: '/disclaimer', label: 'Medical Disclaimer' },
  { href: '/hipaa',      label: 'HIPAA Notice' },
  { href: '/refund',     label: 'Refund Policy' },
];

test.describe('Footer legal links', () => {
  test.beforeEach(async ({ page }) => {
    // Block external network requests so setContent does not stall on Google Fonts
    await page.route('**/*', (route) => {
      const url = route.request().url();
      if (url.startsWith('http://') || url.startsWith('https://')) {
        route.abort();
      } else {
        route.continue();
      }
    });
    const html = fs.readFileSync(indexHtml, 'utf8');
    await page.setContent(html, { waitUntil: 'commit' });
  });

  for (const { href, label } of LEGAL_LINKS) {
    test(`footer contains "${label}" link`, async ({ page }) => {
      const link = page.locator(`footer a[href="${href}"]`);
      await expect(link).toBeAttached();
    });
  }

  test('footer has all six legal links', async ({ page }) => {
    for (const { href } of LEGAL_LINKS) {
      await expect(page.locator(`footer a[href="${href}"]`)).toBeAttached();
    }
  });
});

test.describe('footer-index.html partial — legal links', () => {
  test('partial contains all six legal link hrefs', () => {
    const html = fs.readFileSync(footerPartialHtml, 'utf8');
    for (const { href } of LEGAL_LINKS) {
      expect(html).toContain(`href="${href}"`);
    }
  });
});
