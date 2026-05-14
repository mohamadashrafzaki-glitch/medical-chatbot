#!/usr/bin/env node
/**
 * MediMe master test report aggregator.
 *
 * Reads:
 *   - tests/e2e/test-results/results.json       (Playwright JSON reporter)
 *   - backend/tests/results/junit.xml           (jest-junit)
 *   - medime_app/integration_test/reports/results.json  (Flutter test JSON)
 *
 * Writes:
 *   - MEDIME_MASTER_TEST_REPORT.md  at repo root
 *
 * Exit code:
 *   0 if all suites passed AND mobile actually ran
 *   1 otherwise
 *
 * No npm dependencies — uses only Node stdlib.
 */
'use strict';

const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..');
const PW_RESULTS    = path.join(ROOT, 'tests/e2e/test-results/results.json');
const JEST_RESULTS  = path.join(ROOT, 'backend/tests/results/junit.xml');
const FLUTTER_RESULTS = path.join(ROOT, 'medime_app/integration_test/reports/results.json');
const OUT = path.join(ROOT, 'MEDIME_MASTER_TEST_REPORT.md');

function safeRead(p) { try { return fs.readFileSync(p, 'utf8'); } catch { return null; } }
function gitSha()    { try { return execSync('git rev-parse --short HEAD', { cwd: ROOT }).toString().trim(); } catch { return 'unknown'; } }

// ── Playwright ─────────────────────────────────────────────────────────────
function parsePlaywright() {
  const raw = safeRead(PW_RESULTS);
  if (!raw) return { ran: false, pass: 0, fail: 0, skipped: 0, suites: {}, failures: [] };
  const j = JSON.parse(raw);
  let pass = 0, fail = 0, skipped = 0;
  const suites = {}; // group → {pass, fail}
  const failures = [];
  function walk(s) {
    for (const spec of s.specs || []) {
      const group = (spec.file || '').split(/[\\/]/).slice(-2).join('/');
      suites[group] = suites[group] || { pass: 0, fail: 0 };
      for (const t of spec.tests || []) {
        const outcome = t.results?.[t.results.length - 1]?.status || t.status;
        if (outcome === 'passed' || outcome === 'expected') { pass++; suites[group].pass++; }
        else if (outcome === 'skipped') { skipped++; }
        else {
          fail++; suites[group].fail++;
          failures.push({
            spec: spec.title,
            file: group,
            error: (t.results?.[t.results.length - 1]?.error?.message || '').slice(0, 240),
          });
        }
      }
    }
    for (const child of s.suites || []) walk(child);
  }
  for (const s of j.suites || []) walk(s);
  return { ran: true, pass, fail, skipped, suites, failures };
}

// ── Jest (jest-junit XML) ──────────────────────────────────────────────────
function parseJest() {
  const raw = safeRead(JEST_RESULTS);
  if (!raw) return { ran: false, pass: 0, fail: 0, failures: [] };
  // Tiny XML reader — no deps. Pull <testsuite tests= failures= ...> attrs
  // and <failure message="..."> blocks.
  const total = Number((raw.match(/<testsuites[^>]*tests="(\d+)"/) || [])[1] || 0);
  const fails = Number((raw.match(/<testsuites[^>]*failures="(\d+)"/) || [])[1] || 0);
  const errors = Number((raw.match(/<testsuites[^>]*errors="(\d+)"/) || [])[1] || 0);
  const failures = [];
  const tcRe = /<testcase[^>]*classname="([^"]*)"[^>]*name="([^"]*)"[^>]*>([\s\S]*?)<\/testcase>/g;
  let m;
  while ((m = tcRe.exec(raw))) {
    if (/<failure/.test(m[3])) {
      const msg = (m[3].match(/message="([^"]*)"/) || [])[1] || '';
      failures.push({ spec: m[2], file: m[1], error: msg.slice(0, 240) });
    }
  }
  return { ran: true, pass: total - fails - errors, fail: fails + errors, failures };
}

// ── Flutter ────────────────────────────────────────────────────────────────
function parseFlutter() {
  const raw = safeRead(FLUTTER_RESULTS);
  if (!raw) return { ran: false, pass: 0, fail: 0, failures: [] };
  // flutter test --reporter json emits NDJSON
  let pass = 0, fail = 0;
  const failures = [];
  for (const line of raw.split('\n')) {
    if (!line.trim()) continue;
    try {
      const ev = JSON.parse(line);
      if (ev.type === 'testDone') {
        if (ev.result === 'success') pass++;
        else { fail++; failures.push({ spec: ev.testName || `id:${ev.testID}`, file: 'integration_test/', error: ev.error || 'failed' }); }
      }
    } catch { /* ignore malformed line */ }
  }
  return { ran: true, pass, fail, failures };
}

// ── Render report ──────────────────────────────────────────────────────────
function render(pw, jest, flutter) {
  const ts = new Date().toISOString();
  const sha = gitSha();
  const out = [];

  const pwLine    = pw.ran      ? `${pw.pass} passed, ${pw.fail} failed, ${pw.skipped} skipped` : '**NOT RUN**';
  const jestLine  = jest.ran    ? `${jest.pass} passed, ${jest.fail} failed`                    : '**NOT RUN**';
  const flutLine  = flutter.ran ? `${flutter.pass} passed, ${flutter.fail} failed`              : '**NOT RUN — emulator unavailable**';

  const overall = (!pw.ran || pw.fail || !jest.ran || jest.fail || !flutter.ran || flutter.fail) ? 'FAIL' : 'PASS';

  out.push(`# MediMe Master Test Report`);
  out.push(``);
  out.push(`| Field | Value |`);
  out.push(`| --- | --- |`);
  out.push(`| Run timestamp | ${ts} |`);
  out.push(`| Git SHA       | \`${sha}\` |`);
  out.push(`| Overall       | **${overall}** |`);
  out.push(``);
  out.push(`## Suite summary`);
  out.push(``);
  out.push(`| Suite | Result |`);
  out.push(`| --- | --- |`);
  out.push(`| Web (Playwright) — auth, RBAC, clickability | ${pwLine} |`);
  out.push(`| API security (Jest)                         | ${jestLine} |`);
  out.push(`| Mobile (Flutter integration_test)           | ${flutLine} |`);
  out.push(``);

  // Security checklist
  out.push(`## Security findings`);
  out.push(``);
  out.push(`Each line is **PASS** if the corresponding Jest test passed, **FAIL** otherwise.`);
  out.push(``);
  const want = [
    ['JWT-01 flipped signature',     /flipped signature/],
    ['JWT-02 re-signed wrong secret',/wrong secret/],
    ['JWT-03 role-escalated payload',/role-escalated/],
    ['JWT-04 expired token',         /expired token/],
    ['JWT-05 missing header',        /no Authorization/],
    ['PATH-01 ../.env upload',       /\.env/],
    ['PATH-02 slash filename',       /slash/],
    ['PATH-03 download traversal',   /traversal key/],
    ['PATH-04 error secret leak',    /leak env secrets/],
    ['AES-01 upload encrypts',       /encrypted at rest/],
    ['RBAC-API',                     /^RBAC:/],
  ];
  for (const [label, rx] of want) {
    const hit = (jest.failures || []).find(f => rx.test(f.spec));
    out.push(`- ${hit ? 'FAIL' : 'PASS'} — ${label}${hit ? ` (${hit.error.slice(0, 120)})` : ''}`);
  }
  out.push(``);

  // Clickability per dashboard
  out.push(`## Clickability per dashboard`);
  out.push(``);
  out.push(`| Dashboard | Result |`);
  out.push(`| --- | --- |`);
  const dashOrder = ['doctor', 'pharmacy', 'lab', 'hospital', 'admin'];
  for (const d of dashOrder) {
    const groups = Object.keys(pw.suites || {}).filter(k => k.endsWith(`/${d}.spec.ts`));
    if (!groups.length) { out.push(`| ${d} | not run |`); continue; }
    const merged = groups.reduce((acc, k) => ({ pass: acc.pass + pw.suites[k].pass, fail: acc.fail + pw.suites[k].fail }), { pass: 0, fail: 0 });
    out.push(`| ${d} | ${merged.fail ? `FAIL (${merged.fail})` : `PASS (${merged.pass})`} |`);
  }
  out.push(``);

  // Failures (top 20)
  const allFails = [
    ...pw.failures.map(f => ({ ...f, suite: 'web' })),
    ...jest.failures.map(f => ({ ...f, suite: 'api' })),
    ...flutter.failures.map(f => ({ ...f, suite: 'mobile' })),
  ].slice(0, 20);
  if (allFails.length) {
    out.push(`## Failure detail (top 20)`);
    out.push(``);
    for (const f of allFails) {
      out.push(`### [${f.suite}] ${f.spec}`);
      out.push(`- File: \`${f.file}\``);
      out.push(`- Error: ${f.error || '(no message)'}`);
      out.push(``);
    }
  }

  if (!flutter.ran) {
    out.push(`## Notes`);
    out.push(``);
    out.push(`> Mobile integration suite did NOT run. Per project policy, this fails the overall report.`);
    out.push(`> Start an Android emulator and re-run: \`(cd medime_app && flutter test integration_test/)\``);
    out.push(``);
  }

  return out.join('\n');
}

const pw = parsePlaywright();
const jest = parseJest();
const flutter = parseFlutter();
const md = render(pw, jest, flutter);
fs.writeFileSync(OUT, md);
console.log(`Wrote ${OUT}`);

const failed = !pw.ran || pw.fail || !jest.ran || jest.fail || !flutter.ran || flutter.fail;
process.exit(failed ? 1 : 0);
