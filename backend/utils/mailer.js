const https = require('https');
const logger = require('./logger');

let apiKey = null;

function initMailer() {
  if (!process.env.RESEND_API_KEY) {
    logger.warn('RESEND_API_KEY not set — emails will not be sent');
    return;
  }
  apiKey = process.env.RESEND_API_KEY;
  logger.info('Mailer ready (Resend)');
}

async function sendMail({ to, subject, html, text }) {
  if (!apiKey) {
    logger.warn({ to, subject }, '[MAILER] No API key — skipping email');
    return false;
  }
  const body = JSON.stringify({
    from: `MediMe <${process.env.SMTP_FROM || 'noreply@medime.dev'}>`,
    to: Array.isArray(to) ? to : [to],
    subject,
    html,
    text,
  });
  return new Promise((resolve) => {
    const req = https.request({
      hostname: 'api.resend.com',
      path: '/emails',
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${apiKey}`,
        'Content-Type': 'application/json',
        'Content-Length': Buffer.byteLength(body),
      },
    }, (res) => {
      let data = '';
      res.on('data', chunk => data += chunk);
      res.on('end', () => {
        if (res.statusCode >= 200 && res.statusCode < 300) {
          const resendId = (() => { try { return JSON.parse(data).id; } catch { return null; } })();
          logger.info({ to, subject, resendId }, '[MAILER] sent');
          resolve(true);
        } else {
          logger.error({ statusCode: res.statusCode, body: data }, '[MAILER] Resend error');
          resolve(false);
        }
      });
    });
    req.on('error', (err) => {
      logger.error({ err }, '[MAILER] Request failed');
      resolve(false);
    });
    req.write(body);
    req.end();
  });
}

module.exports = { initMailer, sendMail };
