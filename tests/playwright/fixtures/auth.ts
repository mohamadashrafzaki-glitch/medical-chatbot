import { Page, request } from '@playwright/test';
import { API_URL } from '../playwright.config';
import { TEST_PASSWORD } from './seed';
import { ciHeaders } from './ci';

export interface Session {
  accessToken: string;
  refreshToken: string;
  user: { id: string; email: string; role: string };
}

const _cache = new Map<string, Session>();

export async function loginViaApi(
  email: string,
  password: string,
): Promise<Session> {
  const key = `${API_URL}|${email}`;
  if (_cache.has(key)) return _cache.get(key)!;
  const ctx = await request.newContext({ extraHTTPHeaders: ciHeaders });
  const res = await ctx.post(`${API_URL}/auth/login`, { data: { email, password } });
  if (!res.ok()) {
    const body = await res.text();
    await ctx.dispose();
    throw new Error(`loginViaApi(${email}) failed: ${res.status()} ${body}`);
  }
  const data = await res.json();
  await ctx.dispose();
  _cache.set(key, data);
  return data;
}

export async function seedSession(page: Page, baseUrl: string, session: Session) {
  await page.goto(`${baseUrl}/`, { waitUntil: 'domcontentloaded' });
  await page.evaluate((s: Session) => {
    localStorage.setItem('access_token', s.accessToken);
    localStorage.setItem('refresh_token', s.refreshToken);
    localStorage.setItem('user', JSON.stringify(s.user));
  }, session);
}

export function getCredentials(role: string): { email: string; password: string } {
  const defaultPw = process.env.TEST_PASSWORD || TEST_PASSWORD;
  const map: Record<string, { email: string; password: string }> = {
    patient:  { email: process.env.TEST_PATIENT_EMAIL  || 'patient.e2e@medime.dev', password: process.env.TEST_PATIENT_PASSWORD  || defaultPw },
    doctor:   { email: process.env.TEST_DOCTOR_EMAIL   || '', password: process.env.TEST_DOCTOR_PASSWORD   || defaultPw },
    lab:      { email: process.env.TEST_LAB_EMAIL      || '', password: process.env.TEST_LAB_PASSWORD      || defaultPw },
    pharmacy: { email: process.env.TEST_PHARMACY_EMAIL || '', password: process.env.TEST_PHARMACY_PASSWORD || defaultPw },
    hospital: { email: process.env.TEST_HOSPITAL_EMAIL || '', password: process.env.TEST_HOSPITAL_PASSWORD || defaultPw },
    staff:    { email: process.env.TEST_STAFF_EMAIL    || '', password: process.env.TEST_STAFF_PASSWORD    || defaultPw },
    admin:    { email: process.env.ADMIN_EMAIL         || '', password: process.env.ADMIN_PASSWORD || '' },
  };
  const creds = map[role];
  if (!creds?.email) throw new Error(`No credentials for role "${role}" — set TEST_${role.toUpperCase()}_EMAIL and TEST_PASSWORD env vars`);
  return creds;
}

// Convenience: login by role name (looks up credentials from env vars).
export async function loginAsRole(role: string): Promise<Session> {
  const { email, password } = getCredentials(role);
  return loginViaApi(email, password);
}

// Convenience: login and seed localStorage so dashboards see a valid session.
export async function loginAs(page: Page, role: string, baseUrl: string): Promise<Session> {
  const { email, password } = getCredentials(role);
  const session = await loginViaApi(email, password);
  await seedSession(page, baseUrl, session);
  return session;
}
