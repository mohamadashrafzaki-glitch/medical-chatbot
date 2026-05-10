require('dotenv').config();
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
const { initAdmin } = require('./utils/initAdmin');
const { initFirebase } = require('./utils/fcm');
const { initMailer } = require('./utils/mailer');
const { globalRateLimiter } = require('./middleware/rateLimiter');
const errorHandler = require('./middleware/errorHandler');

const app = express();
app.set('trust proxy', 1);
const server = http.createServer(app);

// Socket.IO for real-time notifications
const io = new Server(server, {
  cors: {
    origin: process.env.CORS_ORIGIN ? process.env.CORS_ORIGIN.split(',') : ['http://localhost:3001', 'http://localhost:3002'],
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
      connectSrc: ["'self'", 'wss:', 'ws:']
    }
  },
  hsts: { maxAge: 31536000, includeSubDomains: true }
}));
app.use(hpp());
app.use(compression());

// ── CORS ──
// Allow the configured production origins plus ANY localhost port — needed for
// Flutter web dev server, integration tests, and admin/provider portals running
// locally. The localhost regex is safe because no public domain can match it.
const _staticOrigins = process.env.CORS_ORIGIN
  ? process.env.CORS_ORIGIN.split(',')
  : ['http://localhost:3001', 'http://localhost:3002'];
app.use(cors({
  origin: (origin, cb) => {
    // Allow non-browser requests (curl, mobile apps) which send no Origin header
    if (!origin) return cb(null, true);
    if (_staticOrigins.includes(origin)) return cb(null, true);
    // Match http://localhost:<port> and http://127.0.0.1:<port>
    if (/^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin)) return cb(null, true);
    return cb(new Error('Not allowed by CORS'), false);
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

// ── Correlation ID ──
app.use((req, res, next) => {
  req.correlationId = req.headers['x-correlation-id'] || require('uuid').v4();
  res.setHeader('X-Correlation-ID', req.correlationId);
  next();
});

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

// ── Health Check ──
app.get('/api/health', (req, res) => {
  res.json({ status: 'ok', timestamp: new Date().toISOString(), version: '2.0.0' });
});

// ── 404 Handler ──
app.use((req, res) => {
  res.status(404).json({ error: 'Route not found' });
});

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
  // Auto-join the authenticated user's private room
  socket.join(`user:${socket.userId}`);
  console.log(`Socket connected: ${socket.id} (user: ${socket.userId})`);

  socket.on('disconnect', () => {
    console.log(`Socket disconnected: ${socket.id}`);
  });
});

// ── Start Server ──
const PORT = process.env.PORT || 3000;

async function startServer() {
  try {
    await testConnection();
    await initAdmin();
    initFirebase();
    initMailer();
    server.listen(PORT, () => {
      console.log(`✅ MediMe API running on port ${PORT}`);
      console.log(`📡 Environment: ${process.env.NODE_ENV || 'development'}`);
    });
  } catch (err) {
    console.error('❌ Failed to start server:', err.message);
    process.exit(1);
  }
}

// Graceful shutdown
process.on('SIGTERM', async () => {
  console.log('SIGTERM received. Shutting down gracefully...');
  server.close(async () => {
    await pool.end();
    process.exit(0);
  });
});

startServer();

module.exports = { app, server, io };
