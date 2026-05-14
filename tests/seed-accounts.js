// Zero-dep seeder. Run: node tests/seed-accounts.js
const http = require('http');

const API = process.env.API_URL || 'http://localhost:3100';
const PASS = 'TestPass!@#123';

const accts = [
  { email: 'patient.e2e@medime.dev',  password: PASS, role: 'patient',
    firstName: 'E2E', lastName: 'Patient' },
  { email: 'doctor.e2e@medime.dev',   password: PASS, role: 'doctor',
    firstName: 'E2E', lastName: 'Doctor',
    specialization: 'General Medicine', licenseNumber: 'E2E-DOC-001' },
  { email: 'pharmacy.e2e@medime.dev', password: PASS, role: 'pharmacy',
    firstName: 'E2E', lastName: 'Pharmacy',
    pharmacyName: 'E2E Pharmacy', licenseNumber: 'E2E-PHR-001' },
  { email: 'lab.e2e@medime.dev',      password: PASS, role: 'lab',
    firstName: 'E2E', lastName: 'Lab',
    labName: 'E2E Lab', licenseNumber: 'E2E-LAB-001' },
  { email: 'hospital.e2e@medime.dev', password: PASS, role: 'hospital',
    firstName: 'E2E', lastName: 'Hospital',
    hospitalName: 'E2E Hospital', licenseNumber: 'E2E-HOS-001' },
];

function post(path, body) {
  const url = new URL(API + path);
  const data = JSON.stringify(body);
  return new Promise((resolve, reject) => {
    const req = http.request({
      hostname: url.hostname, port: url.port, path: url.pathname,
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'Content-Length': Buffer.byteLength(data) },
    }, res => {
      let buf = '';
      res.on('data', c => buf += c);
      res.on('end', () => resolve({ status: res.statusCode, body: buf }));
    });
    req.on('error', reject);
    req.write(data); req.end();
  });
}

(async () => {
  for (const a of accts) {
    const r = await post('/api/auth/register', a);
    const ok = r.status === 200 || r.status === 201 || r.status === 409 || (r.status === 400 && r.body.toLowerCase().includes('already'));
    console.log(`${ok ? 'OK ' : 'FAIL'}  ${a.role.padEnd(8)} ${a.email}  status=${r.status}`);
    if (!ok) { console.error(`  body: ${r.body.slice(0, 200)}`); process.exit(1); }
  }
})();
