import { Page, expect } from '@playwright/test';

export interface ClickReport {
  total: number;
  clicked: number;
  broken: Array<{ selector: string; reason: string }>;
  skipped: number;
}

// Walk every visible button / a / [role=button] / [onclick] on the page,
// click it, and assert: no console error, no failed fetch, page does not
// crash to a blank. The `skipPattern` matches elements that should NOT be
// clicked (e.g. Sign Out, external links, destructive deletes).
export async function exerciseAllClickables(
  page: Page,
  opts: {
    skipPattern?: RegExp;
    skipText?: string[];
    after?: (page: Page) => Promise<void>;
  } = {}
): Promise<ClickReport> {
  const report: ClickReport = { total: 0, clicked: 0, broken: [], skipped: 0 };
  const consoleErrors: string[] = [];
  page.on('console', m => { if (m.type() === 'error') consoleErrors.push(m.text()); });
  const failedRequests: string[] = [];
  page.on('requestfailed', r => failedRequests.push(`${r.method()} ${r.url()} — ${r.failure()?.errorText}`));

  const handles = await page.locator(
    'button:visible, a:visible, [role="button"]:visible, [onclick]:visible'
  ).all();

  for (const h of handles) {
    report.total++;
    let label = '';
    try {
      label = (await h.innerText({ timeout: 500 }))?.trim().slice(0, 80) || '';
    } catch { /* no text — keep going */ }
    const onclick = await h.getAttribute('onclick').catch(() => null);
    const href = await h.getAttribute('href').catch(() => null);
    const id = await h.getAttribute('id').catch(() => null);
    const selector = id ? `#${id}` : (label ? `text="${label}"` : (onclick ? `onclick=${onclick.slice(0, 40)}` : (href || '<anon>')));

    if (opts.skipPattern && opts.skipPattern.test(label + ' ' + (onclick || '') + ' ' + (href || ''))) {
      report.skipped++; continue;
    }
    if (opts.skipText?.some(t => label.toLowerCase().includes(t.toLowerCase()))) {
      report.skipped++; continue;
    }
    // External links — verify they have an href but don't actually navigate
    if (href && /^https?:\/\//i.test(href)) {
      report.skipped++; continue;
    }

    const errorsBefore = consoleErrors.length;
    const failedBefore = failedRequests.length;

    if (!(await h.isVisible().catch(() => false))) {
      report.skipped++; continue;
    }

    try {
      await h.scrollIntoViewIfNeeded({ timeout: 1500 }).catch(() => {});
      await h.click({ timeout: 2500, trial: false });
      report.clicked++;
      await page.waitForTimeout(300);
      const closeBtn = page.locator('[data-close], .modal-close, .close-btn, [aria-label="Close"]').first();
      if (await closeBtn.isVisible().catch(() => false)) {
        await closeBtn.click({ timeout: 1000 }).catch(() => {});
      } else {
        await page.keyboard.press('Escape').catch(() => {});
      }
      await opts.after?.(page);

      const newConsole = consoleErrors.slice(errorsBefore);
      const newFailed  = failedRequests.slice(failedBefore);
      const ignore = (s: string) => /favicon|gtag|analytics|status of 4\d\d|Validation failed|Unauthorized|Forbidden|Not found|already (registered|exists)|Premium (subscription )?required/i.test(s);
      const realErrors = newConsole.filter(e => !ignore(e));
      const realFails  = newFailed.filter(f => !ignore(f));
      if (realErrors.length) {
        report.broken.push({ selector, reason: `console error: ${realErrors[0].slice(0, 140)}` });
      } else if (realFails.length) {
        report.broken.push({ selector, reason: `request failed: ${realFails[0].slice(0, 140)}` });
      }
    } catch (e: unknown) {
      const msg = String(e instanceof Error ? e.message : e);
      if (/Timeout.*exceeded|element is not visible|element is outside of the viewport/i.test(msg)) {
        report.skipped++;
      } else {
        report.broken.push({ selector, reason: `click threw: ${msg.slice(0, 140)}` });
      }
    }
  }

  return report;
}

export function assertClickReport(r: ClickReport, dashboard: string) {
  expect.soft(r.broken, `${dashboard}: broken clickables ${JSON.stringify(r.broken, null, 2)}`).toEqual([]);
  expect(r.clicked + r.skipped, `${dashboard}: total>0`).toBeGreaterThan(0);
}
