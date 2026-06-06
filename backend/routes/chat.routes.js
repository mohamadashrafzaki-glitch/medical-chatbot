const router = require('express').Router();
const logger = require('../utils/logger');
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { chatRateLimiter } = require('../middleware/rateLimiter');
const { validate, schemas } = require('../middleware/validation');
const { GoogleGenerativeAI } = require('@google/generative-ai');
const axios = require('axios');

router.use(authenticate);

// On-prem LangGraph triage engine (Ollama-backed), reached over ngrok tunnel.
const TRIAGE_URL = (process.env.TRIAGE_URL || '').replace(/\/$/, '');
const TRIAGE_SHARED_KEY = process.env.TRIAGE_SHARED_KEY || '';

const genAI = new GoogleGenerativeAI(process.env.GEMINI_API_KEY);

const SYSTEM_PROMPT = `You are DoctorBot, an AI-powered medical assistant embedded in the MediMe health app.

CRITICAL RULES:
1. You are NOT a licensed physician. Always remind users to consult a real doctor for serious concerns.
2. In ANY emergency situation (chest pain, difficulty breathing, severe bleeding, stroke symptoms, suicidal thoughts), IMMEDIATELY recommend calling 911/emergency services.
3. You can provide general health education, symptom information, and wellness tips.
4. Never diagnose conditions definitively. Use phrases like "this could be", "you may want to ask your doctor about".
5. Never prescribe medications. You can mention common OTC remedies with the caveat to check with a pharmacist.
6. Be empathetic, clear, and concise.
7. If the user's language is Arabic, respond in Arabic.
8. Suggest booking a doctor through the app when appropriate.
9. For medication questions, suggest checking the "My Medication" section.
10. Keep responses focused and under 300 words unless the user asks for detailed information.

You are a trusted, caring health companion. Be warm but professional.`;

// POST /api/chat/message
router.post('/message', chatRateLimiter, validate(schemas.chatMessage), async (req, res, next) => {
  try {
    const { sessionId, message } = req.body;
    let currentSessionId = sessionId;

    // Create session if none
    if (!currentSessionId) {
      const session = await query(
        `INSERT INTO chat_sessions (patient_id, title) VALUES ($1, $2) RETURNING id`,
        [req.user.id, message.substring(0, 100)]
      );
      currentSessionId = session.rows[0].id;
    }

    // Save user message
    await query(
      'INSERT INTO chat_messages (session_id, role, content) VALUES ($1, $2, $3)',
      [currentSessionId, 'user', message]
    );

    // Get chat history for context
    const history = await query(
      'SELECT role, content FROM chat_messages WHERE session_id = $1 ORDER BY created_at ASC LIMIT 20',
      [currentSessionId]
    );

    // Build Gemini chat
    const model = genAI.getGenerativeModel({ model: 'gemini-2.0-flash' });
    const chat = model.startChat({
      history: [
        { role: 'user', parts: [{ text: SYSTEM_PROMPT }] },
        { role: 'model', parts: [{ text: 'I understand. I am DoctorBot, ready to help with health questions while always recommending professional medical consultation for serious matters.' }] },
        ...history.rows.slice(0, -1).map(m => ({
          role: m.role === 'user' ? 'user' : 'model',
          parts: [{ text: m.content }]
        }))
      ]
    });

    const result = await chat.sendMessage(message);
    const aiResponse = result.response.text();

    // Save AI response
    await query(
      'INSERT INTO chat_messages (session_id, role, content) VALUES ($1, $2, $3)',
      [currentSessionId, 'assistant', aiResponse]
    );

    // Update session title if first message
    if (!sessionId) {
      await query('UPDATE chat_sessions SET title = $1 WHERE id = $2', [message.substring(0, 100), currentSessionId]);
    }

    res.json({ sessionId: currentSessionId, response: aiResponse });
  } catch (err) {
    logger.error({ err }, 'Chat error');

    const isQuota = err.message?.includes('429') || err.message?.includes('quota') || err.message?.includes('RESOURCE_EXHAUSTED');
    const response = isQuota
      ? 'DoctorBot is temporarily unavailable due to high usage (AI quota limit reached). Please try again later. For urgent medical concerns, contact your doctor or call emergency services.'
      : 'I apologize, but I am experiencing a temporary issue. Please try again in a moment, or if this is urgent, please call emergency services or visit your nearest hospital.';
    res.json({ sessionId: req.body.sessionId, response });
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

// POST /api/chat/sessions/:id/summarize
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

    const model = genAI.getGenerativeModel({ model: 'gemini-2.0-flash' });
    const summaryPrompt = `Summarize this medical chat conversation. Extract:
1. A short title (max 10 words)
2. Key symptoms mentioned
3. Main recommendations given
4. Any alert/warning items

Format as JSON: {"title":"...","symptoms":"...","recommendations":"...","alert":"..."}

Conversation:
${messages.rows.map(m => `${m.role}: ${m.content}`).join('\n')}`;

    const result = await model.generateContent(summaryPrompt);
    const summaryText = result.response.text();

    let summary;
    try {
      const jsonMatch = summaryText.match(/\{[\s\S]*\}/);
      summary = JSON.parse(jsonMatch ? jsonMatch[0] : summaryText);
    } catch {
      summary = { title: 'Chat Summary', symptoms: summaryText, recommendations: '', alert: '' };
    }

    await query(
      `INSERT INTO chat_summaries (session_id, patient_id, title, symptoms, recommendations, alert_message)
       VALUES ($1,$2,$3,$4,$5,$6) RETURNING *`,
      [req.params.id, req.user.id, summary.title, summary.symptoms, summary.recommendations, summary.alert]
    );

    res.json(summary);
  } catch (err) { next(err); }
});

// POST /api/chat/triage — patient-only structured triage via on-prem engine.
// Flutter never calls the engine directly; this proxy holds the shared key and
// enforces JWT + patient role. The engine thread is keyed per chat session.
router.post('/triage', authorize('patient'), chatRateLimiter, validate(schemas.chatMessage), async (req, res, next) => {
  try {
    if (!TRIAGE_URL) {
      return res.status(503).json({ error: 'Triage engine not configured.' });
    }

    const { sessionId, message } = req.body;
    let currentSessionId = sessionId;

    if (!currentSessionId) {
      const session = await query(
        `INSERT INTO chat_sessions (patient_id, title) VALUES ($1, $2) RETURNING id`,
        [req.user.id, message.substring(0, 100)]
      );
      currentSessionId = session.rows[0].id;
    }

    await query(
      'INSERT INTO chat_messages (session_id, role, content) VALUES ($1, $2, $3)',
      [currentSessionId, 'user', message]
    );

    const { data } = await axios.post(
      `${TRIAGE_URL}/triage`,
      { session_id: `triage-${currentSessionId}`, message },
      { headers: { 'X-Triage-Key': TRIAGE_SHARED_KEY }, timeout: 90000 }
    );

    await query(
      'INSERT INTO chat_messages (session_id, role, content) VALUES ($1, $2, $3)',
      [currentSessionId, 'assistant', data.response_text || '']
    );

    res.json({ sessionId: currentSessionId, ...data });
  } catch (err) {
    // Graceful fallback: never leak 500 to the patient chat UI. Any failure to
    // reach or parse the triage engine returns a calm, safe message + 200, so
    // the Flutter ChatBloc renders guidance instead of an error bubble.
    logger.error({ err: { message: err.message, code: err.code, status: err.response?.status, data: err.response?.data } }, 'Triage proxy error');

    const fallback =
      'I am unable to run a structured triage right now. For urgent symptoms — chest pain, '
      + 'difficulty breathing, severe bleeding, or stroke signs — call your local emergency number '
      + 'immediately. Otherwise, please try again shortly or book a doctor through the app.';

    return res.json({
      sessionId: req.body.sessionId,
      status: 'error',
      response_text: fallback,
    });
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
