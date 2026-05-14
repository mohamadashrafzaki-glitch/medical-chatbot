import { Page, request } from '@playwright/test';
import { TEST_EMAILS, TEST_PASSWORD, Role } from './seed';

const API = process.env.API_URL || 'http://localhost:3000';

export interface Session {
  accessToken: string;
  refreshToken: string;
  user: { id: string; email: string; role: string };
}

// Token cache — keyed by email+API. Prevents the auth rate-limiter from
// blowing up when many specs each call loginViaApi(role).
const _sessionCache = new Map<string, Session>();

export async function loginViaApi(role: Role | 'admin', emailOverride?: string, passwordOverride?: string): Promise<Session> {
  const email = emailOverride || TEST_EMAILS[role as Role] || process.env.ADMIN_EMAIL!;
  const password = passwordOverride || (role === 'admin' ? process.env.ADMIN_PASSWORD! : TEST_PASSWORD);
  const cacheKey = `${API}|${email}`;
  if (_sessionCache.has(cacheKey)) return _sessionCache.get(cacheKey)!;

  const ctx = await request.newContext({ baseURL: API });
  const res = await ctx.post('/api/auth/login', { data: { email, password } });
  if (!res.ok()) {
    const body = await res.text();
    await ctx.dispose();
    throw new Error(`loginViaApi(${role}) failed: ${res.status()} ${body}`);
  }
  const data = await res.json();
  await ctx.dispose();
  _sessionCache.set(cacheKey, data);
  return data;
}

// Seed localStorage so the dashboard's role-guard sees a valid session.
export async function seedSession(page: Page, baseUrl: string, session: Session) {
  await page.goto(`${baseUrl}/`, { waitUntil: 'domcontentloaded' });
  await page.addInitScript(s => {
    localStorage.setItem('access_token', s.accessToken);
    localStorage.setItem('refresh_token', s.refreshToken);
    localStorage.setItem('user', JSON.stringify(s.user));
  }, session);
  // Re-load so the init script applies on the actual target page.
  await page.evaluate(s => {
    localStorage.setItem('access_token', s.accessToken);
    localStorage.setItem('refresh_token', s.refreshToken);
    localStorage.setItem('user', JSON.stringify(s.user));
  }, session);
}

export async function loginAs(page: Page, role: Role | 'admin', baseUrl: string): Promise<Session> {
  const session = await loginViaApi(role);
  await seedSession(page, baseUrl, session);
  return session;
}
