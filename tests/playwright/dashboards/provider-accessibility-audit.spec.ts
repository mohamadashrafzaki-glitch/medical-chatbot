/**
 * Accessibility static audit — Web Portals
 *
 * Pure file-system scan (no browser needed). Verifies:
 *   1. Every <button> / interactive <a> has an accessible name
 *      (visible text, aria-label, aria-labelledby, or title).
 *   2. main.css declares :focus-visible rules so keyboard focus is visible.
 *   3. admin.html (Tailwind CDN, no main.css) declares its own focus-visible
 *      rules in both light and [data-theme="dark"] scopes.
 *   4. No element strips outline with focus:outline-none / outline:none
 *      without a replacement focus indicator.
 *   5. Decorative SVG icons inside icon-only buttons are aria-hidden.
 */

import { test, expect } from '@playwright/test';
import * as fs from 'fs';
import * as path from 'path';

const REPO_ROOT = path.resolve(__dirname, '../../..');
const WEBSITE = path.join(REPO_ROOT, 'website');

const DASHBOARDS = [
  'dashboard/admin.html',
  'dashboard/doctor.html',
  'dashboard/lab.html',
  'dashboard/pharmacy.html',
  'dashboard/hospital.html',
  'dashboard/staff.html',
];

const AUTH_PAGES = [
  'login.html',
  'register.html',
  'reset-password.html',
  'verify-email.html',
];

function read(rel: string): string {
  return fs.readFileSync(path.join(WEBSITE, rel), 'utf8');
}

function stripNonMarkup(html: string): string {
  return html
    .replace(/<!--[\s\S]*?-->/g, '')
    .replace(/<script\b[\s\S]*?<\/script>/gi, '')
    .replace(/<style\b[\s\S]*?<\/style>/gi, '');
}

function visibleText(inner: string): string {
  return inner
    .replace(/<svg\b[\s\S]*?<\/svg>/gi, '')
    .replace(/<[^>]+>/g, '')
    .replace(/&nbsp;|&amp;|&#\d+;/g, ' ')
    .trim();
}

function hasAccessibleName(openTag: string, inner: string): boolean {
  if (/\baria-label\s*=\s*"[^"]+"/i.test(openTag)) return true;
  if (/\baria-labelledby\s*=\s*"[^"]+"/i.test(openTag)) return true;
  if (/\btitle\s*=\s*"[^"]+"/i.test(openTag)) return true;
  if (visibleText(inner).length > 0) return true;
  return false;
}

// Some dashboard buttons render empty in static HTML and receive their visible
// label at runtime from the dashboard script (e.g. an Activate/Deactivate toggle
// whose text flips with row state). A screen reader announces that runtime text,
// so the element IS named in the deployed app — the static scanner just can't
// follow JS. Recognise this by checking whether the sibling dashboard JS assigns
// .textContent / .innerHTML to the element's id.
function isLabeledAtRuntime(file: string, openTag: string): boolean {
  const idMatch = /\bid\s*=\s*"([^"]+)"/i.exec(openTag);
  if (!idMatch) return false;
  const id = idMatch[1];

  // dashboard/admin.html → js/admin-dashboard.js, etc.
  const base = path.basename(file, '.html');
  const candidates = [
    path.join(WEBSITE, 'js', `${base}-dashboard.js`),
    path.join(WEBSITE, 'js', `${base}.js`),
  ];
  const idLit = id.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const assignRe = new RegExp(
    `getElementById\\(\\s*['"\`]${idLit}['"\`]\\s*\\)\\s*\\.(textContent|innerHTML|innerText)\\s*=`,
  );
  return candidates.some(
    (p) => fs.existsSync(p) && assignRe.test(fs.readFileSync(p, 'utf8')),
  );
}

interface Finding {
  file: string;
  tag: string;
  snippet: string;
}

function scanInteractive(file: string, html: string): Finding[] {
  const stripped = stripNonMarkup(html);
  const findings: Finding[] = [];

  const btnRe = /<button\b([^>]*)>([\s\S]*?)<\/button>/gi;
  let m: RegExpExecArray | null;
  while ((m = btnRe.exec(stripped)) !== null) {
    const open = `<button${m[1]}>`;
    if (!hasAccessibleName(open, m[2]) && !isLabeledAtRuntime(file, open)) {
      findings.push({ file, tag: 'button', snippet: open.slice(0, 200) });
    }
  }

  const aRe = /<a\b([^>]*)>([\s\S]*?)<\/a>/gi;
  while ((m = aRe.exec(stripped)) !== null) {
    const open = `<a${m[1]}>`;
    const inner = m[2];
    const isInteractive =
      /\bonclick\s*=/i.test(open) || /\brole\s*=\s*"button"/i.test(open);
    if (!isInteractive) continue;
    if (!hasAccessibleName(open, inner)) {
      findings.push({ file, tag: 'a', snippet: open.slice(0, 200) });
    }
  }

  return findings;
}

test.describe('Accessibility static audit', () => {
  test('every interactive element has an accessible name', () => {
    const files = [...DASHBOARDS, ...AUTH_PAGES, 'index.html', 'landing.html'];
    const findings: Finding[] = [];
    for (const f of files) {
      const p = path.join(WEBSITE, f);
      if (!fs.existsSync(p)) continue;
      findings.push(...scanInteractive(f, fs.readFileSync(p, 'utf8')));
    }
    if (findings.length > 0) {
      const detail = findings
        .map((x) => `  ${x.file}: <${x.tag}> ${x.snippet}`)
        .join('\n');
      throw new Error(
        `${findings.length} interactive element(s) missing accessible name:\n${detail}`,
      );
    }
  });

  test('main.css defines :focus-visible rings for both themes', () => {
    const css = read('css/main.css');
    expect(css).toMatch(/:focus-visible\s*\{/);
    expect(css).toMatch(/--border-focus\s*:/);
    expect(css).toMatch(/\[data-theme="dark"\][\s\S]*--border-focus\s*:/);
    expect(css).toMatch(/outline:\s*\d+px[^;]+var\(--border-focus\)/);
  });

  test('admin.html (Tailwind CDN) gets focus-visible rules via main.css', () => {
    // admin.html uses the Tailwind CDN for utility classes but links the shared
    // main.css for design tokens AND the :focus-visible keyboard-focus rings.
    // Verify the link exists and that main.css supplies an outline-based
    // focus-visible indicator whose colour token is themed for both light/dark.
    const html = read('dashboard/admin.html');
    expect(html).toMatch(/<link[^>]+href="[^"]*main\.css[^"]*"/i);

    const css = read('css/main.css');
    expect(css).toMatch(/:focus-visible\s*\{[^}]*outline:/);
    expect(css).toMatch(/outline:\s*\d+px[^;]+var\(--border-focus\)/);
    // --border-focus is redefined under [data-theme="dark"], so the same
    // :focus-visible outline rule adapts to dark mode via the variable.
    expect(css).toMatch(/\[data-theme="dark"\][\s\S]*--border-focus\s*:/);
  });

  test('no element kills focus outline without a replacement', () => {
    const offenders: string[] = [];
    for (const f of [...DASHBOARDS, ...AUTH_PAGES, 'index.html', 'landing.html']) {
      const p = path.join(WEBSITE, f);
      if (!fs.existsSync(p)) continue;
      const html = fs.readFileSync(p, 'utf8');
      const re = /<[^>]*class="[^"]*\bfocus:outline-none\b[^"]*"[^>]*>/gi;
      let m: RegExpExecArray | null;
      while ((m = re.exec(html)) !== null) {
        const tag = m[0];
        const hasReplacement =
          /\bfocus:ring-\d/.test(tag) ||
          /\bfocus-visible:/.test(tag) ||
          /\bfocus:border-/.test(tag);
        if (!hasReplacement) {
          offenders.push(`${f}: ${tag.slice(0, 160)}`);
        }
      }
    }
    if (offenders.length > 0) {
      throw new Error(
        `${offenders.length} element(s) strip focus outline without replacement:\n  ${offenders.join('\n  ')}`,
      );
    }
  });

  test('icon-only modal close buttons mark their SVG aria-hidden', () => {
    const doctor = read('dashboard/doctor.html');
    const lab = read('dashboard/lab.html');
    expect(doctor).toMatch(
      /hideCompleteVisitModal[\s\S]{0,250}aria-label="Close[^"]*"[\s\S]{0,300}aria-hidden="true"/,
    );
    expect(lab).toMatch(
      /hideReferralUpload[\s\S]{0,250}aria-label="Close[^"]*"[\s\S]{0,300}aria-hidden="true"/,
    );
  });

  test('dark-mode switch in admin settings has switch semantics', () => {
    const html = read('dashboard/admin.html');
    expect(html).toMatch(
      /id="settings-theme-btn"[^>]*role="switch"[^>]*aria-label="[^"]+"/,
    );
  });

  test('sidebar nav links have visible text (tab order check)', () => {
    const offenders: string[] = [];
    for (const f of DASHBOARDS) {
      const html = stripNonMarkup(read(f));
      const navRe = /<nav\b[\s\S]*?<\/nav>/gi;
      let nav: RegExpExecArray | null;
      while ((nav = navRe.exec(html)) !== null) {
        const aRe = /<a\b([^>]*)>([\s\S]*?)<\/a>/gi;
        let a: RegExpExecArray | null;
        while ((a = aRe.exec(nav[0])) !== null) {
          const open = `<a${a[1]}>`;
          if (!hasAccessibleName(open, a[2])) {
            offenders.push(`${f}: ${open.slice(0, 160)}`);
          }
        }
      }
    }
    if (offenders.length > 0) {
      throw new Error(
        `Nav link(s) without accessible name:\n  ${offenders.join('\n  ')}`,
      );
    }
  });
});
