/**
 * API seed helpers for presentation clips.
 *
 * Each portal clip is independent and seeds its own prerequisite state via the
 * backend API (patient books, doctor completes visit, etc.) so the UI footage
 * always has real data to act on. Live target: medime.dev.
 */
import { APIRequestContext, request } from '@playwright/test';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import { API_URL } from '../playwright.config';
import { loginViaApi } from '../fixtures/auth';

// Disk-persisted token cache. Access tokens live ~15min; reuse across test runs
// to avoid the backend's 5-attempt login rate limiter during iteration.
const CACHE_FILE = path.join(os.tmpdir(), 'medime-presentation-tokens.json');
const TOKEN_TTL_MS = 12 * 60 * 1000;

function readCache(): Record<string, { tokens: Tokens; savedAt: number }> {
  try { return JSON.parse(fs.readFileSync(CACHE_FILE, 'utf8')); } catch { return {}; }
}
function writeCache(c: Record<string, { tokens: Tokens; savedAt: number }>): void {
  try { fs.writeFileSync(CACHE_FILE, JSON.stringify(c)); } catch { /* best-effort */ }
}

export const ACCOUNTS = {
  patient:  { email: 'alice.johnson@medime-test.com',   password: 'password123' }, // no MFA — clean API seed
  doctor:   { email: 'dr.adam.smith@medime-test.com',   password: 'password123' }, // Cardiology
  lab:      { email: 'precisionlab@medime-test.com',    password: 'password123' },
  pharmacy: { email: 'medcare.pharmacy@medime-test.com', password: 'password123' },
} as const;

interface Tokens { accessToken: string; refreshToken: string; user: { id: string; email: string; role: string } }

const U = (p: string) => `${API_URL}${p}`; // absolute — avoid leading-slash origin resolution dropping /api

export async function api(): Promise<APIRequestContext> {
  return request.newContext();
}

/**
 * Token acquisition that respects the IP-keyed auth limiter (20 logins / 15min):
 *  1. fresh cached access token (<12min)         -> reuse, zero network
 *  2. cached refresh token                        -> POST /auth/refresh (NOT auth-limited)
 *  3. nothing cached                              -> POST /auth/login (auth-limited; first time only)
 * The `user` object is captured at first login and carried across refreshes
 * (refresh does not return it but seedSession needs it).
 */
export async function login(_ctx: APIRequestContext, email: string, password: string): Promise<Tokens> {
  const cache = readCache();
  const hit = cache[email];
  if (hit?.tokens?.accessToken && Date.now() - hit.savedAt < TOKEN_TTL_MS) return hit.tokens;

  if (hit?.tokens?.refreshToken) {
    const refreshed = await tryRefresh(hit.tokens);
    if (refreshed) { cache[email] = { tokens: refreshed, savedAt: Date.now() }; writeCache(cache); return refreshed; }
  }

  const s = await loginViaApi(email, password);
  if ((s as any).requiresMfa || !s.accessToken) throw new Error(`login(${email}) needs MFA / no token — use an MFA-free account`);
  cache[email] = { tokens: s as Tokens, savedAt: Date.now() };
  writeCache(cache);
  return s as Tokens;
}

// Rotate access token via /auth/refresh. Keeps the original user object.
async function tryRefresh(prev: Tokens): Promise<Tokens | null> {
  const ctx = await request.newContext();
  try {
    const res = await ctx.post(U('/auth/refresh'), { data: { refreshToken: prev.refreshToken } });
    if (!res.ok()) return null;
    const body = await res.json();
    if (!body.accessToken) return null;
    return { accessToken: body.accessToken, refreshToken: body.refreshToken || prev.refreshToken, user: prev.user };
  } catch { return null; }
  finally { await ctx.dispose(); }
}

function authHeaders(t: Tokens) {
  return { Authorization: `Bearer ${t.accessToken}` };
}

/** Find the Cardiology doctor's public id (matches dr.adam.smith). */
export async function findCardiologyDoctorId(ctx: APIRequestContext, t: Tokens): Promise<string> {
  const res = await ctx.get(U('/doctors?specialty=Cardiology'), { headers: authHeaders(t) });
  if (!res.ok()) throw new Error(`GET /doctors ${res.status()} ${await res.text()}`);
  const body = await res.json();
  const list = Array.isArray(body) ? body : body.data ?? body.doctors ?? [];
  const adam = list.find((d: any) => (d.email || '').includes('adam.smith')) || list[0];
  if (!adam) throw new Error('No cardiology doctor found');
  return adam.id;
}

/**
 * Patient books an appointment with the given doctor today (or next weekday),
 * trying successive 30-min slots to dodge the double-booking unique index.
 * Returns the created appointment id.
 */
export async function bookAppointment(ctx: APIRequestContext, patient: Tokens, doctorId: string): Promise<string> {
  const date = nextWeekday();
  const slots = ['09:00', '09:30', '10:00', '10:30', '11:00', '11:30', '13:00', '13:30', '14:00', '14:30', '15:00', '15:30', '16:00', '16:30'];
  let lastErr = '';
  for (const startTime of slots) {
    const res = await ctx.post(U('/appointments/book'), {
      headers: authHeaders(patient),
      data: {
        doctorId,
        appointmentDate: date,
        startTime,
        appointmentType: 'consultation',
        notes: 'Chest pain and shortness of breath for two days, worse on stairs. (DoctorBot triage: Cardiology)',
      },
    });
    if (res.ok()) return (await res.json()).id;
    const status = res.status();
    lastErr = `${status} ${await res.text()}`;
    if (status !== 409) throw new Error(`book ${lastErr}`); // only retry on double-book conflict
  }
  throw new Error(`book: all slots taken ${lastErr}`);
}

/** Doctor completes the visit via API, creating a lab referral assigned to a lab. */
export async function completeVisitWithReferral(
  ctx: APIRequestContext, doctor: Tokens, apptId: string, labId: string,
): Promise<{ referralIds: string[] }> {
  const res = await ctx.put(U(`/appointments/${apptId}/complete-visit`), {
    headers: authHeaders(doctor),
    data: {
      nextAction: 'lab',
      diagnosis: 'Stable angina, suspected. Awaiting cardiac workup.',
      referrals: [{ type: 'lab', labId, tests: ['ECG', 'Lipid Panel', 'Troponin'], notes: 'Rule out cardiac ischemia.' }],
    },
  });
  if (!res.ok()) throw new Error(`complete-visit ${res.status()} ${await res.text()}`);
  return res.json();
}

/** Doctor confirms a pending appointment via API (pending -> confirmed). */
export async function confirmAppointment(ctx: APIRequestContext, doctor: Tokens, apptId: string): Promise<void> {
  const res = await ctx.put(U(`/appointments/${apptId}/status`), {
    headers: authHeaders(doctor),
    data: { status: 'confirmed' },
  });
  if (!res.ok()) throw new Error(`confirm ${res.status()} ${await res.text()}`);
}

/** Resolve labs.id for a lab account from the directory. */
export async function findLabId(ctx: APIRequestContext, t: Tokens, emailPart: string): Promise<string> {
  const res = await ctx.get(U('/lab/directory'), { headers: authHeaders(t) });
  if (!res.ok()) throw new Error(`GET /lab/directory ${res.status()} ${await res.text()}`);
  const body = await res.json();
  const list = Array.isArray(body) ? body : body.data ?? [];
  const lab = list.find((l: any) => JSON.stringify(l).toLowerCase().includes(emailPart)) || list[0];
  if (!lab) throw new Error('No lab in directory');
  return lab.id;
}

/** Patient places a pharmacy order so it surfaces in the pharmacy portal. */
export async function placePharmacyOrder(ctx: APIRequestContext, patient: Tokens, pharmacyId: string): Promise<string> {
  const res = await ctx.post(U('/pharmacy/patient-order'), {
    headers: authHeaders(patient),
    data: {
      pharmacyId,
      items: [{ name: 'Atorvastatin', dosage: '20mg', quantity: 30, price: 12.5 }],
      deliveryAddress: '14 Nile St, Cairo',
      notes: 'Refill request — monthly statin.',
    },
  });
  if (!res.ok()) throw new Error(`patient-order ${res.status()} ${await res.text()}`);
  return (await res.json()).orderId;
}

export async function findPharmacyId(ctx: APIRequestContext, t: Tokens, namePart: string): Promise<string> {
  const res = await ctx.get(U('/pharmacy/directory'), { headers: authHeaders(t) });
  if (!res.ok()) throw new Error(`GET /pharmacy/directory ${res.status()} ${await res.text()}`);
  const body = await res.json();
  const list = Array.isArray(body) ? body : body.data ?? [];
  const ph = list.find((p: any) => JSON.stringify(p).toLowerCase().includes(namePart)) || list[0];
  if (!ph) throw new Error('No pharmacy in directory');
  return ph.id;
}

/** Next weekday (Mon–Fri) as YYYY-MM-DD; doctors have Mon–Fri availability. */
function nextWeekday(): string {
  const d = new Date();
  const day = d.getDay();
  if (day === 6) d.setDate(d.getDate() + 2); // Sat -> Mon
  else if (day === 0) d.setDate(d.getDate() + 1); // Sun -> Mon
  return d.toISOString().split('T')[0];
}
