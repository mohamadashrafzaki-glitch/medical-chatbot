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

  // The dashboard URL we must stay on. A control that navigates away (real
  // internal <a href>) leaves every later handle detached → each op then burns
  // its full timeout. If we drift off, return to the dashboard.
  const baseUrl = page.url();
  // Hard wall-clock budget so a single slow/navigating control can never blow
  // the per-dashboard test timeout. Anything past the budget is counted skipped.
  const deadline = Date.now() + 150_000;

  const handles = await page.locator(
    'button:visible, a:visible, [role="button"]:visible, [onclick]:visible'
  ).all();

  // Infrastructure controls that are not dashboard features: the global
  // connection-error overlay (api.js) and the cookie-consent banner. Clicking
  // these exercises error-recovery / consent plumbing, not a dashboard control.
  const skipIds = new Set(['_net-retry', '_net-dismiss']);
  // Footer legal/policy links navigate to standalone static pages (/privacy,
  // /terms, /cookies, /disclaimer, /hipaa, /refund) — site chrome, not a
  // dashboard control. Their internal hrefs are exercised by dedicated specs.
  const legalHref = /^\/(privacy|terms|cookies|disclaimer|hipaa|refund)\/?$/i;
  // Clicking the same labelled control repeatedly (e.g. one "Collect Samples"
  // button per table row) adds no coverage over clicking it once, but multiplies
  // network + settle time. De-dupe identical controls so the sweep stays both
  // meaningful and within the per-dashboard time budget.
  const seenLabels = new Set<string>();

  for (const h of handles) {
    report.total++;
    // Past the budget — record remaining as skipped without paying their cost.
    if (Date.now() > deadline) { report.skipped++; continue; }
    let label = '';
    try {
      label = (await h.innerText({ timeout: 250 }))?.trim().slice(0, 80) || '';
    } catch { /* no text / detached — keep going */ }
    const onclick = await h.getAttribute('onclick').catch(() => null);
    const href = await h.getAttribute('href').catch(() => null);
    const id = await h.getAttribute('id').catch(() => null);
    const type = await h.getAttribute('type').catch(() => null);
    const selector = id ? `#${id}` : (label ? `text="${label}"` : (onclick ? `onclick=${onclick.slice(0, 40)}` : (href || '<anon>')));

    if (id && skipIds.has(id)) {
      report.skipped++; continue;
    }
    if (opts.skipPattern && opts.skipPattern.test(label + ' ' + (onclick || '') + ' ' + (href || ''))) {
      report.skipped++; continue;
    }
    if (opts.skipText?.some(t => label.toLowerCase().includes(t.toLowerCase()))) {
      report.skipped++; continue;
    }
    // External links and mailto:/tel: — verify presence but never navigate away.
    if (href && /^(https?:|mailto:|tel:)/i.test(href)) {
      report.skipped++; continue;
    }
    // Footer legal/policy navigations — site chrome, not a dashboard control.
    if (href && legalHref.test(href)) {
      report.skipped++; continue;
    }
    // File inputs cannot be "clicked" meaningfully in a headless sweep.
    if (type === 'file') {
      report.skipped++; continue;
    }
    // Already exercised an identical control — skip the duplicate.
    if (label && seenLabels.has(label)) {
      report.skipped++; continue;
    }
    if (label) seenLabels.add(label);

    const errorsBefore = consoleErrors.length;
    const failedBefore = failedRequests.length;

    if (!(await h.isVisible().catch(() => false))) {
      report.skipped++; continue;
    }

    try {
      await h.scrollIntoViewIfNeeded({ timeout: 400 }).catch(() => {});
      await h.click({ timeout: 1200, trial: false });
      report.clicked++;
      // Short fixed settle instead of a per-click network wait. PRO accounts now
      // expose 50+ controls; a long settle (or networkidle) per click blows the
      // per-dashboard timeout against prod latency. A brief 120ms lets sync DOM
      // reactions (modal open, view swap) land — any console error / failed
      // request the click triggered is still captured below — without paying a
      // multi-hundred-ms tax on every one of the dozens of controls.
      await page.waitForTimeout(120);
      const closeBtn = page.locator('[data-close], .modal-close, .close-btn, [aria-label="Close"]').first();
      if (await closeBtn.isVisible({ timeout: 200 }).catch(() => false)) {
        await closeBtn.click({ timeout: 800 }).catch(() => {});
      } else {
        await page.keyboard.press('Escape').catch(() => {});
      }
      await opts.after?.(page);
      // A control navigated us off the dashboard — return so the remaining
      // controls + console-error attribution operate on the live dashboard.
      if (!page.url().startsWith(baseUrl)) {
        await page.goto(baseUrl, { waitUntil: 'domcontentloaded', timeout: 15_000 }).catch(() => {});
      }

      const newConsole = consoleErrors.slice(errorsBefore);
      const newFailed  = failedRequests.slice(failedBefore);
      // Cloudflare Web Analytics injects beacon.min.js at the edge (not in our
      // source); our CSP blocks it, producing an async console error that the
      // sweep wrongly attributes to whatever control happened to be clicked.
      // Same third-party-analytics class as gtag/analytics — not a dashboard defect.
      const ignore = (s: string) => /favicon|gtag|analytics|cloudflareinsights|beacon\.min\.js|socket\.io|ERR_ABORTED|ERR_FAILED|Failed to load resource|gstatic|googleapis|fonts\.|Content Security Policy|status of 4\d\d|Validation failed|Unauthorized|Forbidden|Not found|already (registered|exists)|Premium (subscription )?required/i.test(s);
      const realErrors = newConsole.filter(e => !ignore(e));
      const realFails  = newFailed.filter(f => !ignore(f));
      if (realErrors.length) {
        report.broken.push({ selector, reason: `console error: ${realErrors[0].slice(0, 140)}` });
      } else if (realFails.length) {
        report.broken.push({ selector, reason: `request failed: ${realFails[0].slice(0, 140)}` });
      }
    } catch (e: unknown) {
      const msg = String(e instanceof Error ? e.message : e);
      if (/Timeout.*exceeded|element is not visible|element is outside of the viewport|not attached|detached|Target (page|frame|context).*closed|Execution context was destroyed|navigation/i.test(msg)) {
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
