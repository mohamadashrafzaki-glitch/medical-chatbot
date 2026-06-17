import * as fs from 'fs';
import * as path from 'path';

/**
 * Worker-side .env loader. Playwright does NOT re-run the config module's
 * top-level side effects in worker processes, so specs that read
 * `process.env.ADMIN_URL` / `API_URL` / `RATE_LIMIT_CI_SECRET` directly see
 * undefined in workers and fall back to localhost (ERR_CONNECTION_REFUSED).
 * This module is imported by the auth/seed fixtures (which every authed spec
 * imports), so importing it populates process.env early in every worker.
 */
function loadEnvFile(): void {
  try {
    const envFile = path.resolve(__dirname, '../../../.env');
    for (const line of fs.readFileSync(envFile, 'utf8').split(/\r?\n/)) {
      const t = line.trim();
      if (!t || t.startsWith('#')) continue;
      const eq = t.indexOf('=');
      if (eq === -1) continue;
      const k = t.slice(0, eq).trim();
      const v = t.slice(eq + 1).trim().replace(/^['"]|['"]$/g, '');
      if (!(k in process.env)) process.env[k] = v;
    }
  } catch {
    /* no .env — fixtures fall back to their own defaults */
  }
}
loadEnvFile();

export const CI_SECRET = process.env.RATE_LIMIT_CI_SECRET || '';

export const ciHeaders: Record<string, string> = CI_SECRET
  ? { 'x-ci-bypass-secret': CI_SECRET }
  : {};
