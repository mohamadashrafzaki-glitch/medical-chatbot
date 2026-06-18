'use strict';
/**
 * Dynamic medication scheduling API.
 *   GET  /api/med-schedule/lifestyle-profile        load decrypted rhythm
 *   POST /api/med-schedule/lifestyle-profile        upsert encrypted rhythm
 *   POST /api/med-schedule/medications/:id/rule      attach rule + first dose
 *   GET  /api/med-schedule/doses?from&to             upcoming doses
 *   PUT  /api/med-schedule/doses/:id/taken           close loop + shift next
 *   PUT  /api/med-schedule/doses/:id/skip            skip without shift
 */

const Joi = require('joi');
const router = require('express').Router();
const { authenticate, authorize } = require('../middleware/auth');
const { validate } = require('../middleware/validation');
const { query } = require('../config/database');
const repo = require('../services/scheduling/scheduleRepository');
const { computeNextDoseTime } = require('../services/scheduling/computeNextDose');

router.use(authenticate);

const HHMM = Joi.string().pattern(/^([01]\d|2[0-3]):[0-5]\d$/);
const ANCHOR = Joi.string().valid('wake', 'breakfast', 'lunch', 'dinner', 'bedtime');

const profileSchema = Joi.object({
  timezone: Joi.string().max(64).allow(null, '').default('UTC'),
  mealOffsetMinutes: Joi.number().integer().min(0).max(180).default(30),
  times: Joi.object({
    wake: HHMM.required(), breakfast: HHMM.required(), lunch: HHMM.required(),
    dinner: HHMM.required(), bedtime: HHMM.required(),
  }).required(),
});

const ruleSchema = Joi.object({
  paradigm: Joi.string().valid('interval', 'lifestyle_anchored').required(),
  intervalMinutes: Joi.number().integer().min(15).max(10080)
    .when('paradigm', { is: 'interval', then: Joi.required() }),
  driftCapMinutes: Joi.number().integer().min(0).max(1440).default(120),
  respectSleepWindow: Joi.boolean().default(true),
  anchorPoints: Joi.array().items(ANCHOR).min(1)
    .when('paradigm', { is: 'lifestyle_anchored', then: Joi.required() }),
  anchorOffsetMinutes: Joi.number().integer().min(-180).max(180).default(-30),
  reminderIntervalMinutes: Joi.number().integer().min(1).max(120).default(10),
  reminderMaxAttempts: Joi.number().integer().min(1).max(20).default(6),
  escalateToCaregiver: Joi.boolean().default(false),
  startsOn: Joi.string().isoDate().required(),
  endsOn: Joi.string().isoDate().allow(null),
  firstDoseAt: Joi.string().isoDate().allow(null), // interval: optional explicit first dose
});

// ── lifestyle profile ───────────────────────────────────────────────────────

router.get('/lifestyle-profile', authorize('patient'), async (req, res, next) => {
  try {
    const profile = await repo.getDecryptedProfile(req.user.id);
    if (!profile) return res.status(404).json({ error: 'No lifestyle profile yet' });
    res.json(profile);
  } catch (err) { next(err); }
});

router.post('/lifestyle-profile', authorize('patient'), validate(profileSchema),
  async (req, res, next) => {
    try {
      const saved = await repo.upsertProfile(req.user.id, req.body);
      res.status(201).json({ id: saved.id, onboardedAt: saved.onboarded_at });
    } catch (err) { next(err); }
  });

// ── attach rule + materialize first dose ─────────────────────────────────────

router.post('/medications/:id/rule', authorize('patient', 'doctor'), validate(ruleSchema),
  async (req, res, next) => {
    try {
      // ownership / existence check
      const med = await query('SELECT id, patient_id FROM medications WHERE id = $1', [req.params.id]);
      if (med.rows.length === 0) return res.status(404).json({ error: 'Medication not found' });
      const patientId = med.rows[0].patient_id;
      if (req.user.role === 'patient' && patientId !== req.user.id) {
        return res.status(403).json({ error: 'Not your medication' });
      }

      if (req.body.paradigm === 'lifestyle_anchored') {
        const profile = await repo.getDecryptedProfile(patientId);
        if (!profile) return res.status(409).json({
          error: 'Lifestyle profile required before anchored dosing',
          code: 'PROFILE_REQUIRED',
        });
      }

      const rule = await repo.createRule(patientId, req.params.id, req.body);

      // First dose: interval starts now (or explicit firstDoseAt); anchored = next anchor.
      const now = new Date();
      let first;
      if (rule.paradigm === 'interval') {
        const at = req.body.firstDoseAt ? new Date(req.body.firstDoseAt) : now;
        first = { expectedAt: at, scheduledAt: at, anchor: null };
      } else {
        const profile = await repo.getDecryptedProfile(patientId);
        first = computeNextDoseTime(rule, null, profile, now);
      }
      const dose = first ? await repo.materializeDose(rule, first) : null;
      if (dose) await repo.cacheNextDose(req.params.id, first.scheduledAt);

      res.status(201).json({ rule, firstDose: dose });
    } catch (err) { next(err); }
  });

// ── doses ────────────────────────────────────────────────────────────────────

router.get('/doses', authorize('patient'), async (req, res, next) => {
  try {
    const from = req.query.from || new Date().toISOString();
    const to = req.query.to || new Date(Date.now() + 7 * 864e5).toISOString();
    const doses = await repo.listDoses(req.user.id, from, to);
    res.json(doses);
  } catch (err) { next(err); }
});

router.put('/doses/:id/taken', authorize('patient'), async (req, res, next) => {
  try {
    const takenAt = req.body?.takenAt ? new Date(req.body.takenAt) : new Date();
    const result = await repo.markDoseTaken(req.params.id, req.user.id, takenAt);
    if (result.status === 'not_found') return res.status(404).json({ error: 'Dose not found' });
    res.json(result);
  } catch (err) { next(err); }
});

router.put('/doses/:id/skip', authorize('patient'), async (req, res, next) => {
  try {
    const dose = await repo.skipDose(req.params.id, req.user.id);
    if (!dose) return res.status(404).json({ error: 'Dose not found or already resolved' });
    res.json(dose);
  } catch (err) { next(err); }
});

module.exports = router;
