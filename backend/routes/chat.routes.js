const router = require('express').Router();
const logger = require('../utils/logger');
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { chatRateLimiter } = require('../middleware/rateLimiter');
const { validate, schemas } = require('../middleware/validation');
const axios = require('axios');

router.use(authenticate);

// On-prem LangGraph triage engine (Ollama-backed), reached over a tunnel.
// All conversational chat now routes through this engine. Gemini removed.
const TRIAGE_URL = (process.env.TRIAGE_URL || '').replace(/\/$/, '');
const TRIAGE_SHARED_KEY = process.env.TRIAGE_SHARED_KEY || '';

// Calm, safe fallback shown when the triage engine cannot be reached.
const SAFE_FALLBACK =
  'I am unable to run a structured triage right now. For urgent symptoms — chest pain, '
  + 'difficulty breathing, severe bleeding, or stroke signs — call your local emergency number '
  + 'immediately. Otherwise, please try again shortly or book a doctor through the app.';

// Shared triage call: ensures a session, persists the user message, calls the
// engine, persists the assistant reply, and returns the engine payload.
async function runTriage({ sessionId, message, userId }) {
  if (!TRIAGE_URL) {
    const err = new Error('Triage engine not configured.');
    err.code = 'TRIAGE_UNCONFIGURED';
    throw err;
  }

  let currentSessionId = sessionId;
  if (!currentSessionId) {
    const session = await query(
      `INSERT INTO chat_sessions (patient_id, title) VALUES ($1, $2) RETURNING id`,
      [userId, message.substring(0, 100)]
    );
    currentSessionId = session.rows[0].id;
  }

  await query(
    'INSERT INTO chat_messages (session_id, role, content) VALUES ($1, $2, $3)',
    [currentSessionId, 'user', message]
  );

  // Enrich the engine call with the patient's clinical context so it can answer
  // "explain my lab results" / "what about my medications". PHI travels only over
  // the keyed tunnel below — never logged. Context fetch must never break chat.
  let meds = { rows: [] };
  let labs = { rows: [] };
  try {
    [meds, labs] = await Promise.all([
      query(
        'SELECT name, dosage, frequency, schedule_times FROM medications WHERE patient_id = $1 ORDER BY created_at DESC LIMIT 50',
        [userId]
      ),
      query(
        'SELECT result_date, notes FROM lab_results WHERE patient_id = $1 AND is_released = true ORDER BY result_date DESC LIMIT 10',
        [userId]
      ),
    ]);
  } catch (ctxErr) {
    logger.error(
      { err: { message: ctxErr.message, code: ctxErr.code }, medsCount: meds.rows.length, labsCount: labs.rows.length },
      'Triage context fetch failed — proceeding with empty context'
    );
  }

  const context = { medications: meds.rows, lab_results: labs.rows };

  const { data } = await axios.post(
    `${TRIAGE_URL}/triage`,
    { session_id: `triage-${currentSessionId}`, message, context },
    { headers: { 'X-Triage-Key': TRIAGE_SHARED_KEY }, timeout: 90000 }
  );

  await query(
    'INSERT INTO chat_messages (session_id, role, content) VALUES ($1, $2, $3)',
    [currentSessionId, 'assistant', data.response_text || '']
  );

  if (!sessionId) {
    await query('UPDATE chat_sessions SET title = $1 WHERE id = $2', [message.substring(0, 100), currentSessionId]);
  }

  return { currentSessionId, data };
}

// POST /api/chat/message — conversational chat. Proxies the triage engine.
// Returns both `response` (legacy clients) and `response_text` + structured
// fields (current clients) so any app version renders correctly.
router.post('/message', chatRateLimiter, validate(schemas.chatMessage), async (req, res) => {
  const { sessionId, message } = req.body;
  try {
    const { currentSessionId, data } = await runTriage({ sessionId, message, userId: req.user.id });
    const text = data.response_text || '';
    res.json({ sessionId: currentSessionId, response: text, response_text: text, ...data });
  } catch (err) {
    logger.error({ err: { message: err.message, code: err.code, status: err.response?.status } }, 'Chat error');
    res.json({ sessionId, response: SAFE_FALLBACK, response_text: SAFE_FALLBACK, status: 'error' });
  }
});

// GET /api/chat/sessions
router.get('/sessions', async (req, res, next) => {
  try {
    const result = await query(
      'SELECT * FROM chat_sessions WHERE patient_id = $1 ORDER BY updated_at DESC LIMIT 50',
      [req.user.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// GET /api/chat/sessions/:id/messages
router.get('/sessions/:id/messages', async (req, res, next) => {
  try {
    const session = await query(
      'SELECT id FROM chat_sessions WHERE id = $1 AND patient_id = $2',
      [req.params.id, req.user.id]
    );
    if (session.rows.length === 0) return res.status(404).json({ error: 'Session not found' });
    const result = await query(
      'SELECT * FROM chat_messages WHERE session_id = $1 ORDER BY created_at ASC',
      [req.params.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/chat/sessions/:id/summarize — AI summary via on-prem triage engine,
// with a graceful heuristic fallback. One current summary per session.
router.post('/sessions/:id/summarize', chatRateLimiter, async (req, res, next) => {
  try {
    const session = await query(
      'SELECT id FROM chat_sessions WHERE id = $1 AND patient_id = $2',
      [req.params.id, req.user.id]
    );
    if (session.rows.length === 0) return res.status(404).json({ error: 'Session not found' });

    const messages = await query(
      'SELECT role, content FROM chat_messages WHERE session_id = $1 ORDER BY created_at ASC',
      [req.params.id]
    );
    const transcript = messages.rows.map(m => ({ role: m.role, content: m.content }));

    // Build the summary either from the engine or the heuristic fallback.
    let summary;
    try {
      if (!TRIAGE_URL) {
        const err = new Error('Triage engine not configured.');
        err.code = 'TRIAGE_UNCONFIGURED';
        throw err;
      }

      // OPTIONAL clinical context — same shape as runTriage. PHI travels only
      // over the keyed tunnel; never logged. Context fetch must never break.
      let meds = { rows: [] };
      let labs = { rows: [] };
      let context;
      try {
        [meds, labs] = await Promise.all([
          query(
            'SELECT name, dosage, frequency, schedule_times FROM medications WHERE patient_id = $1 ORDER BY created_at DESC LIMIT 50',
            [req.user.id]
          ),
          query(
            'SELECT result_date, notes FROM lab_results WHERE patient_id = $1 AND is_released = true ORDER BY result_date DESC LIMIT 10',
            [req.user.id]
          ),
        ]);
        context = { medications: meds.rows, lab_results: labs.rows };
      } catch (ctxErr) {
        logger.error(
          { err: { message: ctxErr.message, code: ctxErr.code }, medsCount: meds.rows.length, labsCount: labs.rows.length },
          'Summarize context fetch failed — proceeding with empty context'
        );
        context = undefined;
      }

      const { data } = await axios.post(
        `${TRIAGE_URL}/summarize`,
        { session_id: `triage-${req.params.id}`, transcript, context },
        { headers: { 'X-Triage-Key': TRIAGE_SHARED_KEY }, timeout: 90000 }
      );

      summary = {
        title: data.title || 'Chat Summary',
        symptoms: data.key_topics || '',
        recommendations: data.advice_given || '',
        alert: data.red_flags || '',
      };
    } catch (engineErr) {
      // Graceful fallback: never hard-fail summarize. Mirror /triage + /message.
      logger.error(
        { err: { message: engineErr.message, code: engineErr.code, status: engineErr.response?.status }, msgCount: transcript.length },
        'Summarize engine error — falling back to heuristic summary'
      );
      const userMsgs = messages.rows.filter(m => m.role === 'user').map(m => m.content);
      const botMsgs = messages.rows.filter(m => m.role !== 'user').map(m => m.content);
      const firstUser = userMsgs[0] || 'Chat Summary';
      summary = {
        title: firstUser.split(/\s+/).slice(0, 10).join(' '),
        symptoms: userMsgs.join(' | ').substring(0, 1000),
        recommendations: (botMsgs[botMsgs.length - 1] || '').substring(0, 1000),
        alert: '',
      };
    }

    // Replace-per-session: only one current summary per session.
    await query('DELETE FROM chat_summaries WHERE session_id = $1', [req.params.id]);
    const inserted = await query(
      `INSERT INTO chat_summaries (session_id, patient_id, title, symptoms, recommendations, alert_message)
       VALUES ($1,$2,$3,$4,$5,$6) RETURNING *`,
      [req.params.id, req.user.id, summary.title, summary.symptoms, summary.recommendations, summary.alert]
    );

    res.json(inserted.rows[0]);
  } catch (err) { next(err); }
});

// POST /api/chat/triage — patient-only structured triage via on-prem engine.
// Flutter never calls the engine directly; this proxy holds the shared key and
// enforces JWT + patient role. The engine thread is keyed per chat session.
router.post('/triage', authorize('patient'), chatRateLimiter, validate(schemas.chatMessage), async (req, res) => {
  const { sessionId, message } = req.body;
  try {
    const { currentSessionId, data } = await runTriage({ sessionId, message, userId: req.user.id });
    res.json({ sessionId: currentSessionId, ...data });
  } catch (err) {
    // Graceful fallback: never leak 500 to the patient chat UI. Any failure to
    // reach or parse the triage engine returns a calm, safe message + 200, so
    // the Flutter ChatBloc renders guidance instead of an error bubble.
    logger.error({ err: { message: err.message, code: err.code, status: err.response?.status, data: err.response?.data } }, 'Triage proxy error');
    res.json({ sessionId, status: 'error', response_text: SAFE_FALLBACK });
  }
});

// GET /api/chat/summaries
router.get('/summaries', async (req, res, next) => {
  try {
    const result = await query(
      'SELECT * FROM chat_summaries WHERE patient_id = $1 ORDER BY generated_at DESC',
      [req.user.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

module.exports = router;
