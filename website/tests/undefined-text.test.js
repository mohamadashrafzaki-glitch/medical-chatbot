/**
 * Static checks: no unguarded template interpolations that render "undefined"
 * and no missing window-exposed functions called from HTML.
 * Run: node website/tests/undefined-text.test.js
 */
const fs = require('fs');
const path = require('path');

const SITE = path.resolve(__dirname, '..');

let failures = 0;
function pass(msg) { console.log('  PASS', msg); }
function fail(msg) { console.error('  FAIL', msg); failures++; }

// ── 1. doctor-dashboard.js: today-schedule must guard patient_first/last ──
const doctorJs = fs.readFileSync(path.join(SITE, 'js/doctor-dashboard.js'), 'utf8');
if (/\$\{a\.patient_first\}|\$\{a\.patient_last\}/.test(doctorJs)) {
  fail('doctor-dashboard.js: unguarded ${a.patient_first} or ${a.patient_last} can render "undefined"');
} else {
  pass('doctor-dashboard.js: patient_first/last have || \'\' guards');
}

// ── 2. pharmacy-dashboard.js: o.total must be guarded ──
const pharmacyJs = fs.readFileSync(path.join(SITE, 'js/pharmacy-dashboard.js'), 'utf8');
if (/parseFloat\(o\.total\)\.toFixed/.test(pharmacyJs)) {
  fail('pharmacy-dashboard.js: parseFloat(o.total).toFixed without || 0 guard can render "$NaN"');
} else {
  pass('pharmacy-dashboard.js: o.total has guard');
}

// ── 3. admin-dashboard.js: all HTML-called functions must be window-exposed ──
const adminJs = fs.readFileSync(path.join(SITE, 'js/admin-dashboard.js'), 'utf8');
const required = [
  'toggleProfileMenu', 'saveSettingsAccount', 'saveSettingsPassword',
  'settingsThemeToggle', 'exportAnalyticsCSV', 'setPermission',
  'switchTab', 'loadUsers', 'toggleUser', 'upgradeSub',
  'setLicView', 'verifyLicense', 'setLabFilter',
  'updateLabOrderStatus', 'openApptModal', 'saveAppt',
];
for (const fn of required) {
  if (!adminJs.includes(`window.${fn} = ${fn}`)) {
    fail(`admin-dashboard.js: window.${fn} not exported`);
  } else {
    pass(`admin-dashboard.js: window.${fn} exported`);
  }
}

// ── 4. admin-dashboard.js: loadAnalytics2 and loadAccessControl defined ──
for (const fn of ['loadAnalytics2', 'loadAccessControl']) {
  if (!adminJs.includes(`async function ${fn}`)) {
    fail(`admin-dashboard.js: ${fn} not defined`);
  } else {
    pass(`admin-dashboard.js: ${fn} defined`);
  }
}

console.log(`\n${failures === 0 ? 'All checks passed.' : `${failures} check(s) failed.`}`);
process.exit(failures > 0 ? 1 : 0);
