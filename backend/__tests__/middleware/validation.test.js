'use strict';

process.env.JWT_SECRET = 'test-jwt-secret-32chars-minimum-ok';
process.env.AES_ENCRYPTION_KEY = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa0';
process.env.NODE_ENV = 'test';

const Joi = require('joi');
const request = require('supertest');
const express = require('express');
const { validate, schemas } = require('../../middleware/validation');

function makeApp(schema) {
  const app = express();
  app.use(express.json());
  app.post('/test', validate(schema), (req, res) => res.status(200).json({ ok: true, body: req.body }));
  return app;
}

describe('validate middleware — register schema', () => {
  const app = makeApp(schemas.register);

  it('passes with valid patient registration payload', async () => {
    const res = await request(app).post('/test').send({
      email: 'alice@example.com',
      password: 'SecurePass1',
      role: 'patient',
      firstName: 'Alice',
      lastName: 'Smith',
    });
    expect(res.status).toBe(200);
    expect(res.body.ok).toBe(true);
  });

  it('returns 400 when email is missing', async () => {
    const res = await request(app).post('/test').send({
      password: 'SecurePass1',
      role: 'patient',
      firstName: 'Alice',
      lastName: 'Smith',
    });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Validation failed');
    expect(res.body.details).toEqual(expect.arrayContaining([
      expect.objectContaining({ field: 'email' }),
    ]));
  });

  it('returns 400 when password is too short', async () => {
    const res = await request(app).post('/test').send({
      email: 'alice@example.com',
      password: 'short',
      role: 'patient',
      firstName: 'Alice',
      lastName: 'Smith',
    });
    expect(res.status).toBe(400);
    expect(res.body.details).toEqual(expect.arrayContaining([
      expect.objectContaining({ field: 'password' }),
    ]));
  });

  it('strips XSS script tags from string fields before validation', async () => {
    const res = await request(app).post('/test').send({
      email: 'alice@example.com',
      password: 'SecurePass1',
      role: 'patient',
      firstName: '<script>alert(1)</script>Alice',
      lastName: 'Smith',
    });
    // _stripTags removes the tag delimiters but keeps inner text: "alert(1)Alice"
    expect(res.status).toBe(200);
    expect(res.body.body.firstName).not.toContain('<script>');
    expect(res.body.body.firstName).not.toContain('</script>');
  });

  it('returns 400 when email format is invalid', async () => {
    const res = await request(app).post('/test').send({
      email: 'not-an-email',
      password: 'SecurePass1',
      role: 'patient',
      firstName: 'Alice',
      lastName: 'Smith',
    });
    expect(res.status).toBe(400);
    expect(res.body.details[0].field).toBe('email');
  });

  it('reports multiple validation errors at once', async () => {
    const res = await request(app).post('/test').send({
      role: 'patient',
    });
    expect(res.status).toBe(400);
    expect(res.body.details.length).toBeGreaterThan(1);
  });
});

describe('validate middleware — chatMessage schema', () => {
  const app = makeApp(schemas.chatMessage);

  it('passes with valid message', async () => {
    const res = await request(app).post('/test').send({ message: 'I have a headache' });
    expect(res.status).toBe(200);
  });

  it('passes with sessionId null', async () => {
    const res = await request(app).post('/test').send({ sessionId: null, message: 'Hello' });
    expect(res.status).toBe(200);
  });

  it('returns 400 when message is empty', async () => {
    const res = await request(app).post('/test').send({ message: '' });
    expect(res.status).toBe(400);
    expect(res.body.details[0].field).toBe('message');
  });
});

describe('validate middleware — bookAppointment schema', () => {
  const app = makeApp(schemas.bookAppointment);

  it('passes with valid booking payload', async () => {
    const res = await request(app).post('/test').send({
      doctorId: '550e8400-e29b-41d4-a716-446655440000',
      appointmentDate: '2026-06-15',
      startTime: '09:00',
    });
    expect(res.status).toBe(200);
  });

  it('returns 400 when doctorId missing', async () => {
    const res = await request(app).post('/test').send({
      appointmentDate: '2026-06-15',
      startTime: '09:00',
    });
    expect(res.status).toBe(400);
    expect(res.body.details[0].field).toBe('doctorId');
  });
});

describe('validate middleware — prescription schema', () => {
  const app = makeApp(schemas.prescription);

  it('passes with valid prescription', async () => {
    const res = await request(app).post('/test').send({
      patientId: '550e8400-e29b-41d4-a716-446655440000',
      diagnosis: 'Seasonal flu',
      medications: [{ name: 'Aspirin', dosage: '100mg' }],
    });
    expect(res.status).toBe(200);
  });

  it('returns 400 when medications array is empty', async () => {
    const res = await request(app).post('/test').send({
      patientId: '550e8400-e29b-41d4-a716-446655440000',
      diagnosis: 'Flu',
      medications: [],
    });
    expect(res.status).toBe(400);
  });
});

describe('_deepStrip (XSS) — nested objects and arrays', () => {
  const testSchema = Joi.object({
    name: Joi.string().required(),
    tags: Joi.array().items(Joi.string()),
    meta: Joi.object({ note: Joi.string() }),
  });

  const app = makeApp(testSchema);

  it('strips tags from nested object fields', async () => {
    const res = await request(app).post('/test').send({
      name: 'Alice',
      meta: { note: '<b>important</b>' },
    });
    expect(res.status).toBe(200);
    expect(res.body.body.meta.note).toBe('important');
  });

  it('strips tags from array items', async () => {
    const res = await request(app).post('/test').send({
      name: 'Alice',
      tags: ['<script>evil</script>safe', 'normal'],
    });
    expect(res.status).toBe(200);
    // Tag delimiters removed; inner text retained: "evilsafe"
    expect(res.body.body.tags[0]).not.toContain('<script>');
    expect(res.body.body.tags[0]).not.toContain('</script>');
    expect(res.body.body.tags[1]).toBe('normal');
  });
});

describe('validate middleware — labOrder schema', () => {
  const app = makeApp(schemas.labOrder);

  it('passes with valid lab order', async () => {
    const res = await request(app).post('/test').send({
      labId: '550e8400-e29b-41d4-a716-446655440000',
      tests: [{ testName: 'CBC', unitPrice: 50 }],
    });
    expect(res.status).toBe(200);
  });

  it('returns 400 when tests array is empty', async () => {
    const res = await request(app).post('/test').send({
      labId: '550e8400-e29b-41d4-a716-446655440000',
      tests: [],
    });
    expect(res.status).toBe(400);
  });
});

describe('validate middleware — refillOrderStatus schema', () => {
  const app = makeApp(schemas.refillOrderStatus);

  it.each(['pending', 'processing', 'shipped', 'delivered', 'cancelled'])('passes with status=%s', async (status) => {
    const res = await request(app).post('/test').send({ status });
    expect(res.status).toBe(200);
  });

  it('returns 400 with invalid status value', async () => {
    const res = await request(app).post('/test').send({ status: 'returned' });
    expect(res.status).toBe(400);
    expect(res.body.details[0].field).toBe('status');
  });

  it('returns 400 when status is missing', async () => {
    const res = await request(app).post('/test').send({});
    expect(res.status).toBe(400);
  });
});

describe('validate middleware — familyMemberCreate schema', () => {
  const app = makeApp(schemas.familyMemberCreate);

  it('passes with required fields only', async () => {
    const res = await request(app).post('/test').send({ name: 'Jane Doe', relationship: 'spouse' });
    expect(res.status).toBe(200);
  });

  it('passes with all optional fields', async () => {
    const res = await request(app).post('/test').send({
      name: 'Jane Doe',
      relationship: 'spouse',
      dateOfBirth: '1990-05-15',
      bloodType: 'A+',
      primaryDoctor: 'Dr. Smith',
    });
    expect(res.status).toBe(200);
  });

  it('returns 400 when name is missing', async () => {
    const res = await request(app).post('/test').send({ relationship: 'spouse' });
    expect(res.status).toBe(400);
    expect(res.body.details[0].field).toBe('name');
  });

  it('returns 400 when relationship is missing', async () => {
    const res = await request(app).post('/test').send({ name: 'Jane' });
    expect(res.status).toBe(400);
    expect(res.body.details[0].field).toBe('relationship');
  });
});

describe('validate middleware — familyInvite schema', () => {
  const app = makeApp(schemas.familyInvite);

  it('passes with valid email and relationship', async () => {
    const res = await request(app).post('/test').send({ contact: 'jane@example.com', relationship: 'sibling' });
    expect(res.status).toBe(200);
  });

  it('returns 400 with non-email contact', async () => {
    const res = await request(app).post('/test').send({ contact: 'notanemail', relationship: 'sibling' });
    expect(res.status).toBe(400);
    expect(res.body.details[0].field).toBe('contact');
  });

  it('returns 400 when contact is missing', async () => {
    const res = await request(app).post('/test').send({ relationship: 'sibling' });
    expect(res.status).toBe(400);
  });

  it('returns 400 when relationship is missing', async () => {
    const res = await request(app).post('/test').send({ contact: 'jane@example.com' });
    expect(res.status).toBe(400);
  });
});

describe('validate middleware — adminPermission schema', () => {
  const app = makeApp(schemas.adminPermission);

  it('passes with valid tab and enabled=true', async () => {
    const res = await request(app).post('/test').send({ tab: 'users', enabled: true });
    expect(res.status).toBe(200);
  });

  it('passes with enabled=false', async () => {
    const res = await request(app).post('/test').send({ tab: 'appointments', enabled: false });
    expect(res.status).toBe(200);
  });

  it('returns 400 when tab is missing', async () => {
    const res = await request(app).post('/test').send({ enabled: true });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Validation failed');
    expect(res.body.details).toEqual(expect.arrayContaining([
      expect.objectContaining({ field: 'tab' }),
    ]));
  });

  it('returns 400 when enabled is missing', async () => {
    const res = await request(app).post('/test').send({ tab: 'users' });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Validation failed');
    expect(res.body.details).toEqual(expect.arrayContaining([
      expect.objectContaining({ field: 'enabled' }),
    ]));
  });

  it('returns 400 when enabled is not a boolean', async () => {
    const res = await request(app).post('/test').send({ tab: 'users', enabled: 'yes' });
    expect(res.status).toBe(400);
    expect(res.body.details).toEqual(expect.arrayContaining([
      expect.objectContaining({ field: 'enabled' }),
    ]));
  });

  it('returns 400 when tab is empty string', async () => {
    const res = await request(app).post('/test').send({ tab: '', enabled: true });
    expect(res.status).toBe(400);
    expect(res.body.details).toEqual(expect.arrayContaining([
      expect.objectContaining({ field: 'tab' }),
    ]));
  });

  it('passes when unknown fields are present (middleware does not block them)', async () => {
    const res = await request(app).post('/test').send({ tab: 'users', enabled: true, extra: 'injected' });
    expect(res.status).toBe(200);
  });
});

describe('validate middleware — familyInvitationToken schema', () => {
  const app = makeApp(schemas.familyInvitationToken);

  it('passes with a token string', async () => {
    const res = await request(app).post('/test').send({ token: 'abc123def456' });
    expect(res.status).toBe(200);
  });

  it('returns 400 when token is missing', async () => {
    const res = await request(app).post('/test').send({});
    expect(res.status).toBe(400);
    expect(res.body.details[0].field).toBe('token');
  });

  it('returns 400 when token is empty string', async () => {
    const res = await request(app).post('/test').send({ token: '' });
    expect(res.status).toBe(400);
  });
});

describe('BUG-JOI-EMPTYSTR-001 — optional scalar free-form fields accept empty string', () => {
  it('labResult accepts empty notes (optional scalar free-form)', () => {
    const { error } = schemas.labResult.validate({
      resultDate: new Date().toISOString(),
      fileUrl: 'pending:x.pdf',
      notes: '',
    });
    expect(error).toBeUndefined();
  });

  it('bookAppointment accepts empty notes (optional scalar free-form)', () => {
    const { error } = schemas.bookAppointment.validate({
      doctorId: '550e8400-e29b-41d4-a716-446655440000',
      appointmentDate: '2026-06-15',
      startTime: '09:00',
      notes: '',
    });
    expect(error).toBeUndefined();
  });

  it('still rejects missing required field (labResult.resultDate)', () => {
    const { error } = schemas.labResult.validate({});
    expect(error).toBeDefined();
  });

  it('still rejects empty string on a .min(1) field (updateInsurance.provider)', () => {
    const { error } = schemas.updateInsurance.validate({ provider: '' });
    expect(error).toBeDefined();
  });
});
