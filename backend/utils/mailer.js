const https = require('https');

let apiKey = null;

function initMailer() {
  if (!process.env.RESEND_API_KEY) {
    console.warn('⚠️  RESEND_API_KEY not set — emails will not be sent');
    return;
  }
  apiKey = process.env.RESEND_API_KEY;
  console.log('✅ Mailer ready (Resend)');
}

async function sendMail({ to, subject, html, text }) {
  if (!apiKey) {
    console.warn(`[MAILER] No API key — skipping email to ${to}: "${subject}"`);
    return false;
  }
  const body = JSON.stringify({
    from: process.env.SMTP_FROM || 'noreply@medime.dev',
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
          console.log(`[MAILER] Sent "${subject}" to ${to}`);
          resolve(true);
        } else {
          console.error(`[MAILER] Resend error ${res.statusCode}:`, data);
          resolve(false);
        }
      });
    });
    req.on('error', (err) => {
      console.error('[MAILER] Request failed:', err.message);
      resolve(false);
    });
    req.write(body);
    req.end();
  });
}

module.exports = { initMailer, sendMail };
