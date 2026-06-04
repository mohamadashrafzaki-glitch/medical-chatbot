const admin = require('firebase-admin');
const logger = require('./logger');

let firebaseApp = null;
let initialized = false;

function initFirebase() {
  if (initialized) return firebaseApp;
  initialized = true;

  const projectId = process.env.FIREBASE_PROJECT_ID;
  const privateKey = process.env.FIREBASE_PRIVATE_KEY?.replace(/\\n/g, '\n');
  const clientEmail = process.env.FIREBASE_CLIENT_EMAIL;

  if (!projectId || !privateKey || !clientEmail) {
    logger.warn({ msg: 'Firebase credentials not configured — push notifications disabled.' });
    return null;
  }

  try {
    firebaseApp = admin.initializeApp({
      credential: admin.credential.cert({ projectId, privateKey, clientEmail })
    });
    logger.info({ msg: 'Firebase Admin initialized' });
    return firebaseApp;
  } catch (err) {
    logger.error({ msg: 'Firebase init error', error: err.message });
    return null;
  }
}

async function sendPushNotification(fcmToken, title, body, data = {}) {
  if (!firebaseApp) return false;
  try {
    await admin.messaging().send({
      token: fcmToken,
      notification: { title, body },
      data: Object.fromEntries(
        Object.entries(data).map(([k, v]) => [k, String(v)])
      ),
      apns: {
        payload: { aps: { badge: 1, sound: 'default' } }
      },
      android: {
        priority: 'high',
        notification: { sound: 'default', channelId: 'medime_channel' }
      }
    });
    return true;
  } catch (err) {
    if (err.code === 'messaging/registration-token-not-registered') {
      return 'invalid_token';
    }
    logger.error({ msg: 'FCM send error', error: err.message });
    return false;
  }
}

async function sendPushToUser(userId, title, body, data = {}) {
  if (!firebaseApp) return false;
  const { query } = require('../config/database');
  try {
    const result = await query('SELECT fcm_token FROM users WHERE id = $1', [userId]);
    if (result.rows.length === 0 || !result.rows[0].fcm_token) return false;

    const token = result.rows[0].fcm_token;
    const outcome = await sendPushNotification(token, title, body, data);

    if (outcome === 'invalid_token') {
      await query('UPDATE users SET fcm_token = NULL WHERE id = $1', [userId]);
      return false;
    }
    return outcome === true;
  } catch (err) {
    logger.error({ msg: 'sendPushToUser error', error: err.message });
    return false;
  }
}

module.exports = { initFirebase, sendPushNotification, sendPushToUser };
