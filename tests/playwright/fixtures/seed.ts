import { request, APIRequestContext } from '@playwright/test';
import { API_URL } from '../playwright.config';
import { ciHeaders } from './ci';

export type Role = 'patient' | 'doctor' | 'pharmacy' | 'lab' | 'hospital';

export const TEST_PASSWORD = process.env.TEST_PASSWORD || 'TestPass!@#123';

// Prefer env-var accounts (production / CI); fall back to hardcoded e2e addresses.
export const TEST_EMAILS: Record<Role, string> = {
  patient:  process.env.TEST_PATIENT_EMAIL  || 'patient.e2e@medime.dev',
  doctor:   process.env.TEST_DOCTOR_EMAIL   || 'doctor.e2e@medime.dev',
  pharmacy: process.env.TEST_PHARMACY_EMAIL || 'pharmacy.e2e@medime.dev',
  lab:      process.env.TEST_LAB_EMAIL      || 'lab.e2e@medime.dev',
  hospital: process.env.TEST_HOSPITAL_EMAIL || 'hospital.e2e@medime.dev',
};

// Strip /api suffix — API_URL is e.g. "https://medime.dev/api".
const API_BASE = API_URL.replace(/\/api\/?$/, '');

// Idempotent: ignores "email already registered" errors so re-runs are safe.
export async function ensureTestAccounts(): Promise<void> {
  const ctx: APIRequestContext = await request.newContext({
    baseURL: API_BASE,
    extraHTTPHeaders: ciHeaders,
  });

  const seeds: Array<Record<string, unknown>> = [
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
    if ([200, 201, 409, 403, 429].includes(res.status())) continue;
    const txt = await res.text();
    if (txt.toLowerCase().includes('already') || txt.toLowerCase().includes('not available')) continue;
    throw new Error(`Seed ${body.role} (${body.email}) failed: ${res.status()} ${txt}`);
  }
  await ctx.dispose();
}
