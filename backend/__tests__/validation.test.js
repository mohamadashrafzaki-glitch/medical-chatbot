'use strict';

const { validate, schemas } = require('../middleware/validation');

// ── helpers ──────────────────────────────────────────────────────────────────

function makeRes() {
  const res = {};
  res.status = jest.fn().mockReturnValue(res);
  res.json   = jest.fn().mockReturnValue(res);
  return res;
}

function runValidate(schema, body) {
  const req  = { body };
  const res  = makeRes();
  const next = jest.fn();
  validate(schema)(req, res, next);
  return { req, res, next };
}

// ── validate() middleware ─────────────────────────────────────────────────────

describe('validate() middleware', () => {
  test('calls next() on valid body', () => {
    const { next } = runValidate(schemas.login, { email: 'a@b.com', password: 'secret123' });
    expect(next).toHaveBeenCalledWith(/* nothing */);
    expect(next.mock.calls[0]).toHaveLength(0);
  });

  test('returns 400 with details on invalid body', () => {
    const { res, next } = runValidate(schemas.login, { email: 'not-an-email' });
    expect(res.status).toHaveBeenCalledWith(400);
    expect(res.json).toHaveBeenCalledWith(
      expect.objectContaining({ error: 'Validation failed', details: expect.any(Array) })
    );
    expect(next).not.toHaveBeenCalled();
  });

  test('strips HTML tag delimiters from string fields before validation', () => {
    // _deepStrip removes < and > characters; tag content (inner text) is preserved
    const { req, next } = runValidate(schemas.chatMessage, {
      message: '<b>hello</b>',
      sessionId: null,
    });
    expect(next).toHaveBeenCalled();
    expect(req.body.message).not.toContain('<');
    expect(req.body.message).not.toContain('>');
    expect(req.body.message).toContain('hello');
  });

  test('rejects fields that become empty after stripping tags', () => {
    // A message consisting only of an HTML tag becomes empty after strip → fails min(1)
    const { res, next } = runValidate(schemas.chatMessage, {
      message: '<script></script>',
      sessionId: null,
    });
    // stripped message is '' which fails Joi min(1)
    expect(res.status).toHaveBeenCalledWith(400);
    expect(next).not.toHaveBeenCalled();
  });
});

// ── schemas.login ─────────────────────────────────────────────────────────────

describe('schemas.login', () => {
  test('valid', () => {
    const { next } = runValidate(schemas.login, { email: 'doc@hospital.com', password: 'abc12345' });
    expect(next).toHaveBeenCalled();
  });

  test('rejects missing password', () => {
    const { res } = runValidate(schemas.login, { email: 'doc@hospital.com' });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('rejects invalid email', () => {
    const { res } = runValidate(schemas.login, { email: 'notanemail', password: 'abc12345' });
    expect(res.status).toHaveBeenCalledWith(400);
  });
});

// ── schemas.register ──────────────────────────────────────────────────────────

describe('schemas.register', () => {
  const base = { email: 'p@x.com', password: 'password1', firstName: 'A', lastName: 'B', role: 'patient' };

  test('valid patient', () => {
    const { next } = runValidate(schemas.register, base);
    expect(next).toHaveBeenCalled();
  });

  test('rejects short password', () => {
    const { res } = runValidate(schemas.register, { ...base, password: 'short' });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('doctor requires specialization', () => {
    const { res } = runValidate(schemas.register, { ...base, role: 'doctor', licenseNumber: 'LIC123' });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('doctor valid with all required fields', () => {
    const { next } = runValidate(schemas.register, {
      ...base, role: 'doctor', specialization: 'Cardiology', licenseNumber: 'LIC123'
    });
    expect(next).toHaveBeenCalled();
  });
});

// ── schemas.bookAppointment ───────────────────────────────────────────────────

describe('schemas.bookAppointment', () => {
  const valid = {
    doctorId: '00000000-0000-0000-0000-000000000001',
    appointmentDate: '2026-06-10',
    startTime: '09:00',
  };

  test('valid minimal', () => {
    const { next } = runValidate(schemas.bookAppointment, valid);
    expect(next).toHaveBeenCalled();
  });

  test('rejects non-uuid doctorId', () => {
    const { res } = runValidate(schemas.bookAppointment, { ...valid, doctorId: 'not-a-uuid' });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('rejects missing appointmentDate', () => {
    const { res } = runValidate(schemas.bookAppointment, { doctorId: valid.doctorId, startTime: '09:00' });
    expect(res.status).toHaveBeenCalledWith(400);
  });
});

// ── schemas.addMedication ─────────────────────────────────────────────────────

describe('schemas.addMedication', () => {
  test('valid minimal', () => {
    const { next } = runValidate(schemas.addMedication, { name: 'Aspirin' });
    expect(next).toHaveBeenCalled();
  });

  test('rejects negative stockDoses', () => {
    const { res } = runValidate(schemas.addMedication, { name: 'X', stockDoses: -1 });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('rejects invalid schedule time format', () => {
    const { res } = runValidate(schemas.addMedication, { name: 'X', scheduleTimes: ['9am'] });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('accepts valid schedule times', () => {
    const { next } = runValidate(schemas.addMedication, { name: 'X', scheduleTimes: ['08:00', '20:00'] });
    expect(next).toHaveBeenCalled();
  });
});

// ── schemas.refillOrder ───────────────────────────────────────────────────────

describe('schemas.refillOrder', () => {
  test('valid', () => {
    const { next } = runValidate(schemas.refillOrder, {
      pharmacyId: '00000000-0000-0000-0000-000000000002',
      medications: ['Aspirin'],
    });
    expect(next).toHaveBeenCalled();
  });

  test('rejects empty medications array', () => {
    const { res } = runValidate(schemas.refillOrder, {
      pharmacyId: '00000000-0000-0000-0000-000000000002',
      medications: [],
    });
    expect(res.status).toHaveBeenCalledWith(400);
  });
});

// ── schemas.insurance ─────────────────────────────────────────────────────────

describe('schemas.insurance', () => {
  test('valid', () => {
    const { next } = runValidate(schemas.insurance, {
      provider: 'BlueCross', memberId: 'BC-12345', coveragePercentage: 80
    });
    expect(next).toHaveBeenCalled();
  });

  test('rejects coverage > 100', () => {
    const { res } = runValidate(schemas.insurance, {
      provider: 'X', memberId: 'Y', coveragePercentage: 110
    });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('rejects missing memberId', () => {
    const { res } = runValidate(schemas.insurance, { provider: 'X' });
    expect(res.status).toHaveBeenCalledWith(400);
  });
});

// ── schemas.changePassword ────────────────────────────────────────────────────

describe('schemas.changePassword', () => {
  test('valid', () => {
    const { next } = runValidate(schemas.changePassword, {
      currentPassword: 'OldPass1', newPassword: 'NewPass1234'
    });
    expect(next).toHaveBeenCalled();
  });

  test('rejects short newPassword', () => {
    const { res } = runValidate(schemas.changePassword, {
      currentPassword: 'OldPass1', newPassword: 'short'
    });
    expect(res.status).toHaveBeenCalledWith(400);
  });
});

// ── schemas.scheduleItem ──────────────────────────────────────────────────────

describe('schemas.scheduleItem', () => {
  const valid = {
    itemDate: '2026-06-10',
    itemTime: '09:00',
    itemType: 'appointment',
    title: 'Cardiology visit',
  };

  test('valid', () => {
    const { next } = runValidate(schemas.scheduleItem, valid);
    expect(next).toHaveBeenCalled();
  });

  test('rejects invalid itemType', () => {
    const { res } = runValidate(schemas.scheduleItem, { ...valid, itemType: 'yoga' });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('rejects malformed itemTime', () => {
    const { res } = runValidate(schemas.scheduleItem, { ...valid, itemTime: '9am' });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('rejects missing title', () => {
    const { res } = runValidate(schemas.scheduleItem, { ...valid, title: undefined });
    expect(res.status).toHaveBeenCalledWith(400);
  });
});

// ── schemas.crmContact ────────────────────────────────────────────────────────

describe('schemas.crmContact', () => {
  test('valid minimal', () => {
    const { next } = runValidate(schemas.crmContact, { full_name: 'John Doe' });
    expect(next).toHaveBeenCalled();
  });

  test('rejects missing full_name', () => {
    const { res } = runValidate(schemas.crmContact, { phone: '0501234567' });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('rejects invalid email', () => {
    const { res } = runValidate(schemas.crmContact, { full_name: 'X', email: 'notanemail' });
    expect(res.status).toHaveBeenCalledWith(400);
  });
});

// ── schemas.crmInteraction ────────────────────────────────────────────────────

describe('schemas.crmInteraction', () => {
  test('valid call type', () => {
    const { next } = runValidate(schemas.crmInteraction, { type: 'call', notes: 'Discussed refill' });
    expect(next).toHaveBeenCalled();
  });

  test('rejects invalid type', () => {
    const { res } = runValidate(schemas.crmInteraction, { type: 'email' });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('rejects missing type', () => {
    const { res } = runValidate(schemas.crmInteraction, { notes: 'something' });
    expect(res.status).toHaveBeenCalledWith(400);
  });
});

// ── schemas.appointmentStatus ─────────────────────────────────────────────────

describe('schemas.appointmentStatus', () => {
  test('valid confirmed', () => {
    const { next } = runValidate(schemas.appointmentStatus, { status: 'confirmed' });
    expect(next).toHaveBeenCalled();
  });

  test('rejects invalid status', () => {
    const { res } = runValidate(schemas.appointmentStatus, { status: 'cancelled' });
    expect(res.status).toHaveBeenCalledWith(400);
  });
});

// ── schemas.referralUpload ────────────────────────────────────────────────────

describe('schemas.referralUpload', () => {
  test('valid', () => {
    const { next } = runValidate(schemas.referralUpload, {
      resultsPayloadUrl: 'https://r2.medime.dev/results/abc123.pdf'
    });
    expect(next).toHaveBeenCalled();
  });

  test('rejects non-URI', () => {
    const { res } = runValidate(schemas.referralUpload, { resultsPayloadUrl: 'not-a-url' });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('rejects missing field', () => {
    const { res } = runValidate(schemas.referralUpload, {});
    expect(res.status).toHaveBeenCalledWith(400);
  });
});

// ── schemas.verifyLicense ─────────────────────────────────────────────────────

describe('schemas.verifyLicense', () => {
  test('valid', () => {
    const { next } = runValidate(schemas.verifyLicense, { status: 'verified', entityType: 'doctor' });
    expect(next).toHaveBeenCalled();
  });

  test('rejects invalid status', () => {
    const { res } = runValidate(schemas.verifyLicense, { status: 'approved', entityType: 'doctor' });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('rejects invalid entityType', () => {
    const { res } = runValidate(schemas.verifyLicense, { status: 'verified', entityType: 'nurse' });
    expect(res.status).toHaveBeenCalledWith(400);
  });
});

// ── schemas.medicationUpdate ──────────────────────────────────────────────────

describe('schemas.medicationUpdate', () => {
  test('valid with stockDoses only', () => {
    const { next } = runValidate(schemas.medicationUpdate, { stockDoses: 30 });
    expect(next).toHaveBeenCalled();
  });

  test('rejects empty body (min(1))', () => {
    const { res } = runValidate(schemas.medicationUpdate, {});
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('rejects negative stockDoses', () => {
    const { res } = runValidate(schemas.medicationUpdate, { stockDoses: -5 });
    expect(res.status).toHaveBeenCalledWith(400);
  });
});

// ── schemas.completeVisit — medications ───────────────────────────────────────

describe('schemas.completeVisit medications', () => {
  test('accepts a full medications array', () => {
    const { req, next } = runValidate(schemas.completeVisit, {
      diagnosis: 'Hypertension',
      medications: [
        { name: 'Amlodipine', dosage: '5mg', frequency: 'Once daily', duration: '30 days', instructions: 'Morning', price: 12.5 },
      ],
    });
    expect(next).toHaveBeenCalled();
    expect(req.body.medications).toHaveLength(1);
  });

  test('accepts a payload with no medications field (optional, defaulted by handler)', () => {
    // The validate() middleware does not write Joi's coerced value back to
    // req.body, so .default([]) is not observable here — the handler applies the
    // JS default (medications = []). This asserts the field is genuinely optional.
    const { next } = runValidate(schemas.completeVisit, { diagnosis: 'Checkup' });
    expect(next).toHaveBeenCalled();
  });

  test('rejects a medication without a name', () => {
    const { res } = runValidate(schemas.completeVisit, {
      medications: [{ dosage: '5mg' }],
    });
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('rejects a negative price', () => {
    const { res } = runValidate(schemas.completeVisit, {
      medications: [{ name: 'DrugA', price: -1 }],
    });
    expect(res.status).toHaveBeenCalledWith(400);
  });
});
