'use strict';
// Seeds Uptime Kuma (v1, Socket.IO API) with MediMe monitors + email alerting.
// Idempotent — existing monitors (matched by name) are skipped.
// Required env: UPTIME_KUMA_ADMIN_PASSWORD
// Optional:     UPTIME_KUMA_URL, UPTIME_KUMA_ADMIN_USER, ALERT_EMAIL, ADMIN_EMAIL,
//               RESEND_API_KEY|SMTP_PASS, SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_FROM

const { io } = require('socket.io-client');

const URL = process.env.UPTIME_KUMA_URL || 'http://localhost:3001';
const USER = process.env.UPTIME_KUMA_ADMIN_USER || 'admin';
const PASS = process.env.UPTIME_KUMA_ADMIN_PASSWORD;
const ALERT_TO =
  process.env.ALERT_EMAIL || process.env.ADMIN_EMAIL || 'mohamed.ahmedmoussa@medime.dev';
const SMTP_PASS = process.env.RESEND_API_KEY || process.env.SMTP_PASS || '';

const log = (m) => console.log('[monitor] ' + m);

if (!PASS) {
  log('SKIP: UPTIME_KUMA_ADMIN_PASSWORD not set — monitor seeding disabled.');
  process.exit(0);
}

const MONITORS = [
  // Internal health probes — catch service failures before they reach the edge
  { type: 'http', name: 'Backend API', url: 'http://backend:3000/api/health', interval: 60 },
  { type: 'http', name: 'File Service', url: 'http://file-service:8000/health', interval: 120 },
  { type: 'http', name: 'DoctorBot (AI)', url: 'http://backend:3000/api/chat/ai-health', interval: 120 },
  // Triage engine — the LangGraph brain DoctorBot routes to (the real triage path)
  { type: 'http', name: 'Triage Engine', url: 'http://triage-engine:8000/health', interval: 120 },
  // Edge probes — catch Caddy 502/504 and DNS issues
  { type: 'http', name: 'medime.dev', url: 'https://medime.dev', interval: 60 },
  { type: 'http', name: 'admin.medime.dev', url: 'https://admin.medime.dev', interval: 60 },
  { type: 'http', name: 'provider.medime.dev', url: 'https://provider.medime.dev', interval: 60 },
  { type: 'http', name: 'monitor.medime.dev', url: 'https://monitor.medime.dev', interval: 120 },
  // DB container — TCP check on internal port
  { type: 'port', name: 'DB Container (port 5432)', hostname: 'db', port: 5432, interval: 60 },
];

function emitCb(socket, event, ...args) {
  return new Promise((resolve, reject) => {
    const t = setTimeout(() => reject(new Error('timeout: ' + event)), 15000);
    socket.emit(event, ...args, (res) => {
      clearTimeout(t);
      resolve(res || {});
    });
  });
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  const socket = io(URL, { transports: ['websocket'], reconnection: false, timeout: 10000 });

  const existing = new Set();
  socket.on('monitorList', (list) => {
    try {
      Object.values(list || {}).forEach((m) => m && m.name && existing.add(m.name));
    } catch (_) {
      /* ignore */
    }
  });

  const connected = new Promise((resolve, reject) => {
    socket.on('connect', resolve);
    socket.on('connect_error', (e) => reject(e));
    setTimeout(() => reject(new Error('connect timeout')), 12000);
  });

  try {
    await connected;
    log('Connected to Uptime Kuma.');

    // First-time setup — no-op if an admin already exists.
    try {
      const s = await emitCb(socket, 'setup', USER, PASS);
      if (s && s.ok) log('Admin account created.');
    } catch (_) {
      /* already set up */
    }

    const login = await emitCb(socket, 'login', { username: USER, password: PASS, token: '' });
    if (!login.ok) {
      log('ERROR: login failed — ' + (login.msg || 'check UPTIME_KUMA_ADMIN_PASSWORD'));
      socket.close();
      process.exit(1);
    }
    log('Authenticated.');

    // Server pushes monitorList shortly after auth.
    await sleep(1500);

    // SMTP notification (Resend-compatible).
    let notifId = null;
    if (SMTP_PASS) {
      const notif = {
        name: 'MediMe Email Alerts',
        type: 'smtp',
        isDefault: true,
        applyExisting: true,
        smtpHost: process.env.SMTP_HOST || 'smtp.resend.com',
        smtpPort: parseInt(process.env.SMTP_PORT || '587', 10),
        smtpSecure: false,
        smtpUsername: process.env.SMTP_USER || 'resend',
        smtpPassword: SMTP_PASS,
        smtpFrom: process.env.SMTP_FROM || 'alerts@medime.dev',
        smtpTo: ALERT_TO,
      };
      try {
        const r = await emitCb(socket, 'addNotification', notif, null);
        if (r.ok) {
          notifId = r.id;
          log('Notification ready (to=' + ALERT_TO + ').');
        } else {
          log('WARN: notification not created — ' + (r.msg || ''));
        }
      } catch (e) {
        log('WARN: notification error — ' + e.message);
      }
    } else {
      log('No SMTP secret — skipping email notification.');
    }

    const notifList = notifId ? { [notifId]: true } : {};
    let added = 0;
    let skipped = 0;
    for (const m of MONITORS) {
      if (existing.has(m.name)) {
        skipped++;
        continue;
      }
      const monitor = {
        ...m,
        retryInterval: 30,
        maxretries: 2,
        timeout: 30,
        notificationIDList: notifList,
        accepted_statuscodes: ['200-299'],
        active: true,
        upsideDown: false,
        maxredirects: 10,
        ignoreTls: false,
        expiryNotification: false,
        conditions: [], // Uptime Kuma 2.x requires this column (NOT NULL).
      };
      try {
        const r = await emitCb(socket, 'add', monitor);
        if (r.ok) {
          added++;
          log('Created: ' + m.name);
        } else {
          log('WARN: ' + m.name + ' — ' + (r.msg || 'add failed'));
        }
      } catch (e) {
        log('WARN: ' + m.name + ' — ' + e.message);
      }
    }

    log(`Done. added=${added} skipped(existing)=${skipped}`);
    socket.close();
    process.exit(0);
  } catch (e) {
    log('ERROR: ' + e.message);
    socket.close();
    process.exit(1);
  }
})();
