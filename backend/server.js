require('dotenv').config();
const Sentry = require('@sentry/node');
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const compression = require('compression');
const morgan = require('morgan');
const hpp = require('hpp');
const http = require('http');
const jwt = require('jsonwebtoken');
const { Server } = require('socket.io');
const { pool, testConnection } = require('./config/database');
const { closeRedisClient } = require('./config/redis');
const { initAdmin } = require('./utils/initAdmin');
const { initFirebase } = require('./utils/fcm');
const { initMailer } = require('./utils/mailer');
const { startFollowupWorker, getMetrics: getFollowupMetrics } = require('./workers/followup');
const { startExpiryAlertsWorker } = require('./workers/expiry-alerts');
const { startReorderAlertsWorker } = require('./workers/reorder-alerts');
const { startGdprPurgeWorker } = require('./workers/gdprPurge');
const { startAuditRetentionWorker, getMetrics: getAuditRetentionMetrics } = require('./workers/auditRetention');
const { startAppointmentReminderWorker } = require('./workers/appointmentReminderWorker');
const { startReminderWorker } = require('./services/scheduling/reminderWorker');
const { globalRateLimiter } = require('./middleware/rateLimiter');
const errorHandler = require('./middleware/errorHandler');
const { autoAudit } = require('./middleware/audit');
const swaggerUi = require('swagger-ui-express');
const openApiSpec = require('./openapi');
const { buildAllowedOrigins } = require('./utils/cors');
const logger = require('./utils/logger');

// Fail fast when security-critical env vars are missing. R2/Gemini-style
// integrations degrade gracefully and are intentionally NOT required here.
const REQUIRED_ENV = ['JWT_SECRET', 'JWT_REFRESH_SECRET', 'AES_ENCRYPTION_KEY', 'DATABASE_URL'];
const missingEnv = REQUIRED_ENV.filter((name) => !process.env[name]);
if (missingEnv.length > 0) {
  logger.error({ missing: missingEnv }, 'Missing required environment variables — refusing to start');
  process.exit(1);
}

// Validate and build CORS allowlist at startup — throws if any origin is malformed.
const _allowedOrigins = buildAllowedOrigins();

Sentry.init({ dsn: process.env.SENTRY_DSN || '' });

const app = express();
app.set('trust proxy', 1);
const server = http.createServer(app);

// Socket.IO for real-time notifications
const io = new Server(server, {
  cors: {
    origin: _allowedOrigins,
    methods: ['GET', 'POST'],
    credentials: true
  }
});

// Make io accessible in routes
app.set('io', io);

// ── Security Middleware ──
app.use(helmet({
  contentSecurityPolicy: {
    directives: {
      defaultSrc: ["'self'"],
      scriptSrc: ["'self'"],
      styleSrc: ["'self'", "'unsafe-inline'"],
      imgSrc: ["'self'", 'data:', 'https:'],
      connectSrc: ["'self'", 'wss:', 'ws:', 'https:']
    }
  },
  hsts: { maxAge: 31536000, includeSubDomains: true }
}));
app.use(hpp());
app.use(compression());

// ── CORS ──
app.use(cors({
  origin: (origin, cb) => {
    // Allow non-browser requests (mobile apps, curl) which send no Origin header
    if (!origin) return cb(null, true);
    if (_allowedOrigins.includes(origin)) return cb(null, true);
    return cb(null, false);
  },
  credentials: true,
  methods: ['GET', 'POST', 'PUT', 'DELETE', 'PATCH'],
  allowedHeaders: ['Content-Type', 'Authorization', 'X-Correlation-ID']
}));

// ── Body Parsing ──
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true, limit: '10mb' }));

// ── Logging ──
if (process.env.NODE_ENV !== 'test') {
  app.use(morgan('combined'));
}

// ── Rate Limiting ──
app.use(globalRateLimiter);

// ── Audit Logging (all state-changing routes) ──
app.use('/api', autoAudit);

// ── Correlation ID ──
app.use((req, res, next) => {
  req.correlationId = req.headers['x-correlation-id'] || require('uuid').v4();
  res.setHeader('X-Correlation-ID', req.correlationId);
  next();
});

// ── Sentry (v8): request instrumentation is automatic; no requestHandler. ──

// ── Routes ──
app.use('/api/auth', require('./routes/auth.routes'));
app.use('/api/users', require('./routes/users.routes'));
app.use('/api/doctors', require('./routes/doctors.routes'));
app.use('/api/appointments', require('./routes/appointments.routes'));
app.use('/api/medications', require('./routes/medications.routes'));
app.use('/api/refills', require('./routes/refills.routes'));
app.use('/api/family', require('./routes/family.routes'));
app.use('/api/reports', require('./routes/reports.routes'));
app.use('/api/chat', require('./routes/chat.routes'));
app.use('/api/notifications', require('./routes/notifications.routes'));
app.use('/api/admin', require('./routes/admin.routes'));
app.use('/api/pharmacy', require('./routes/pharmacy.routes'));
app.use('/api/hospital', require('./routes/hospital.routes'));
app.use('/api/schedule', require('./routes/schedule.routes'));
app.use('/api/lab', require('./routes/lab.routes'));
app.use('/api/gdpr', require('./routes/gdpr.routes'));
app.use('/api/staff', require('./routes/staff.routes'));
app.use('/api/medical-history', require('./routes/medical-history.routes'));
app.use('/api/upload', require('./routes/upload.routes'));
app.use('/api/files', require('./routes/files.routes'));
app.use('/api/crm', require('./routes/crm.routes'));
app.use('/api/waitlist', require('./routes/waitlist.routes'));
app.use('/api/pro-doctor',   require('./routes/pro-doctor.routes'));
app.use('/api/pro-hospital', require('./routes/pro-hospital.routes'));
app.use('/api/pro-pharmacy', require('./routes/pro-pharmacy.routes'));
app.use('/api/pro-lab',      require('./routes/pro-lab.routes'));
app.use('/api/pro-staff',    require('./routes/pro-staff.routes'));
app.use('/api/billing',      require('./routes/billing.routes'));
app.use('/api/patient-registration', require('./routes/patient-registration.routes'));
app.use('/api/med-schedule', require('./routes/med-schedule.routes'));
app.use('/api/followups', require('./routes/followups.routes'));

// ── API Docs ──
app.use('/api/docs', swaggerUi.serve, swaggerUi.setup(openApiSpec));

// ── Health Check ──
app.get('/api/health', (req, res) => {
  res.json({
    status: 'ok',
    timestamp: new Date().toISOString(),
    version: '2.0.0',
    followupWorker: typeof getFollowupMetrics === 'function' ? getFollowupMetrics() : null,
    auditRetention: typeof getAuditRetentionMetrics === 'function' ? getAuditRetentionMetrics() : null,
  });
});

// ── Patient Password Reset Page ──
app.get('/reset-password', (req, res) => {
  const token = req.query.token || '';
  res.setHeader('Content-Type', 'text/html');
  res.send(`<!DOCTYPE html><html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>MediMe — Reset Password</title>
<style>*{box-sizing:border-box;margin:0;padding:0}body{font-family:Inter,Arial,sans-serif;background:linear-gradient(135deg,#dbeafe,#ede9fe);min-height:100vh;display:flex;align-items:center;justify-content:center;padding:16px}.card{background:#fff;border-radius:16px;padding:40px 32px;max-width:400px;width:100%;box-shadow:0 4px 24px rgba(0,0,0,.08)}h2{color:#1e293b;font-size:20px;margin-bottom:8px}p{color:#475569;font-size:14px;line-height:1.6;margin-bottom:20px}label{display:block;font-size:12px;font-weight:600;color:#64748b;margin-bottom:6px}input{width:100%;padding:12px 16px;border:1.5px solid #e2e8f0;border-radius:8px;font-size:14px;margin-bottom:14px;outline:none}input:focus{border-color:#2563eb}button{width:100%;padding:14px;background:#2563eb;color:#fff;border:none;border-radius:8px;font-size:15px;font-weight:600;cursor:pointer}.toast{position:fixed;bottom:24px;left:50%;transform:translateX(-50%);padding:12px 24px;border-radius:8px;color:#fff;background:#ef4444;z-index:9999}</style></head>
<body><div class="card" id="main">
${token ? `<h2>Set New Password</h2><p>Choose a strong password (min 8 characters).</p>
<label>New Password</label><input type="password" id="pw" placeholder="Minimum 8 characters" autocomplete="new-password">
<label>Confirm Password</label><input type="password" id="pw2" placeholder="Repeat password" autocomplete="new-password">
<button onclick="doReset()">Reset Password</button>` : `<h2>Invalid Link</h2><p>This link is invalid or has expired. Please request a new one from the MediMe app.</p>`}
</div>
<div id="ok" class="card" style="display:none;text-align:center"><h2>Password Reset!</h2><p>Your password has been updated. You can now sign in to MediMe.</p></div>
<script>
const token='${encodeURIComponent(token).replace(/'/g,"\\'")}';
document.addEventListener('keydown',e=>{if(e.key==='Enter')doReset();});
async function doReset(){
  const pw=document.getElementById('pw')?.value||'';
  const pw2=document.getElementById('pw2')?.value||'';
  if(pw.length<8){toast('Password must be at least 8 characters');return;}
  if(pw!==pw2){toast('Passwords do not match');return;}
  const btn=document.querySelector('button');btn.textContent='Resetting…';btn.disabled=true;
  try{
    const r=await fetch('/api/auth/reset-password',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({token,newPassword:pw})});
    const d=await r.json();
    if(!r.ok){toast(d.error||'Reset failed');btn.textContent='Reset Password';btn.disabled=false;return;}
    document.getElementById('main').style.display='none';document.getElementById('ok').style.display='';
  }catch(e){toast('Something went wrong.');btn.textContent='Reset Password';btn.disabled=false;}
}
function toast(msg){const t=document.createElement('div');t.className='toast';t.textContent=msg;document.body.appendChild(t);setTimeout(()=>t.remove(),3000);}
</script></body></html>`);
});

// ── 404 Handler ──
app.use((req, res) => {
  res.status(404).json({ error: 'Route not found' });
});

// ── Sentry (v8) error handler — must be before any other error middleware. ──
Sentry.setupExpressErrorHandler(app);

// ── Error Handler ──
app.use(errorHandler);

// ── Socket.IO — Authenticated Connections Only ──
io.use((socket, next) => {
  const token = socket.handshake.auth?.token
    || socket.handshake.headers?.authorization?.split(' ')[1];

  if (!token) return next(new Error('Authentication required'));

  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    socket.userId = decoded.userId;
    socket.userRole = decoded.role;
    next();
  } catch {
    next(new Error('Invalid or expired token'));
  }
});

io.on('connection', (socket) => {
  socket.join(`user:${socket.userId}`);


});

// ── Start Server ──
const PORT = process.env.PORT || 3000;

async function startServer() {
  // Retry DB connection up to 10 times (30 s total) before giving up
  let dbErr;
  for (let attempt = 1; attempt <= 10; attempt++) {
    try {
      await testConnection();
      dbErr = null;
      break;
    } catch (err) {
      dbErr = err;
      logger.warn({ err, attempt }, `DB attempt ${attempt}/10 failed — retrying in 3 s…`);
      await new Promise(r => setTimeout(r, 3000));
    }
  }
  if (dbErr) {
    logger.error({ err: dbErr }, 'Database unreachable after 10 attempts');
    process.exit(1);
  }

  try {
    await initAdmin();
    initFirebase();
    initMailer();
    startFollowupWorker();
    startExpiryAlertsWorker();
    startReorderAlertsWorker();
    startGdprPurgeWorker();
    startAuditRetentionWorker();
    startAppointmentReminderWorker();
    startReminderWorker(app);
    server.listen(PORT, () => {
      logger.info({ port: PORT, env: process.env.NODE_ENV || 'development' }, 'MediMe API running');
    });
  } catch (err) {
    logger.error({ err }, 'Failed to start server');
    process.exit(1);
  }
}

// Graceful shutdown
process.on('SIGTERM', async () => {
  logger.info('SIGTERM received. Shutting down gracefully...');
  server.close(async () => {
    await closeRedisClient();
    await pool.end();
    process.exit(0);
  });
});

startServer();

module.exports = { app, server, io };

