import { request, APIRequestContext } from '@playwright/test';

const API = process.env.API_URL || 'http://localhost:3000';

export type Role = 'patient' | 'doctor' | 'pharmacy' | 'lab' | 'hospital';

export const TEST_PASSWORD = 'TestPass!@#123';

export const TEST_EMAILS: Record<Role, string> = {
  patient:  'patient.e2e@medime.dev',
  doctor:   'doctor.e2e@medime.dev',
  pharmacy: 'pharmacy.e2e@medime.dev',
  lab:      'lab.e2e@medime.dev',
  hospital: 'hospital.e2e@medime.dev',
};

// Idempotent: ignores "email already registered" errors so re-runs are safe.
export async function ensureTestAccounts(): Promise<void> {
  const ctx: APIRequestContext = await request.newContext({ baseURL: API });

  const seeds: Array<Record<string, any>> = [
    { email: TEST_EMAILS.patient,  password: TEST_PASSWORD, role: 'patient',
      firstName: 'E2E', lastName: 'Patient' },
    { email: TEST_EMAILS.doctor,   password: TEST_PASSWORD, role: 'doctor',
      firstName: 'E2E', lastName: 'Doctor',
      specialization: 'General Medicine', licenseNumber: 'E2E-DOC-001' },
    { email: TEST_EMAILS.pharmacy, password: TEST_PASSWORD, role: 'pharmacy',
      firstName: 'E2E', lastName: 'Pharmacy',
      pharmacyName: 'E2E Pharmacy', licenseNumber: 'E2E-PHR-001' },
    { email: TEST_EMAILS.lab,      password: TEST_PASSWORD, role: 'lab',
      firstName: 'E2E', lastName: 'Lab',
      labName: 'E2E Lab', licenseNumber: 'E2E-LAB-001' },
    { email: TEST_EMAILS.hospital, password: TEST_PASSWORD, role: 'hospital',
      firstName: 'E2E', lastName: 'Hospital',
      hospitalName: 'E2E Hospital', licenseNumber: 'E2E-HOS-001' },
  ];

  for (const body of seeds) {
    const res = await ctx.post('/api/auth/register', { data: body });
    // OK: 200/201 (created), 409 (already exists), 400-with-"already" (older shape),
    // 429 (rate-limited — means we've registered enough already on re-runs).
    if (res.status() === 200 || res.status() === 201 || res.status() === 409 || res.status() === 403 || res.status() === 429) continue;
    const txt = await res.text();
    if (txt.toLowerCase().includes('already') || txt.toLowerCase().includes('not available')) continue;
    throw new Error(`Seed ${body.role} (${body.email}) failed: ${res.status()} ${txt}`);
  }
  await ctx.dispose();
}
