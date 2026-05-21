const Joi = require('joi');

const _TAGS_RE = /<[^>]*>/g;

function _stripTags(val) {
  return typeof val === 'string' ? val.replace(_TAGS_RE, '') : val;
}

function _deepStrip(obj) {
  if (typeof obj === 'string') return _stripTags(obj);
  if (Array.isArray(obj)) return obj.map(_deepStrip);
  if (obj && typeof obj === 'object') {
    const out = {};
    for (const [k, v] of Object.entries(obj)) out[k] = _deepStrip(v);
    return out;
  }
  return obj;
}

const validate = (schema) => {
  return (req, res, next) => {
    req.body = _deepStrip(req.body);
    const { error } = schema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) {
      const errors = error.details.map(d => ({ field: d.path.join('.'), message: d.message }));
      return res.status(400).json({ error: 'Validation failed', details: errors });
    }
    next();
  };
};

// Schemas
const schemas = {
  register: Joi.object({
    email: Joi.string().email().required(),
    password: Joi.string().min(8).max(128).required(),
    role: Joi.string().valid('patient', 'doctor', 'hospital', 'pharmacy', 'lab').default('patient'),
    firstName: Joi.string().min(1).max(100).required(),
    lastName: Joi.string().min(1).max(100).required(),
    phone: Joi.string().max(20),
    language: Joi.string().valid('en', 'ar').default('en'),
    // Doctor-specific
    specialization: Joi.string().max(100).when('role', { is: 'doctor', then: Joi.required() }),
    licenseNumber: Joi.string().max(100).when('role', { is: Joi.valid('doctor', 'hospital', 'pharmacy', 'lab'), then: Joi.required() }),
    // Hospital-specific
    hospitalName: Joi.string().max(255).when('role', { is: 'hospital', then: Joi.required() }),
    // Pharmacy-specific
    pharmacyName: Joi.string().max(255).when('role', { is: 'pharmacy', then: Joi.required() }),
    // Lab-specific
    labName: Joi.string().max(255).when('role', { is: 'lab', then: Joi.required() }),
    availableServices: Joi.array().items(Joi.string().max(100)).max(50).default([])
  }),

  login: Joi.object({
    email: Joi.string().email().required(),
    password: Joi.string().required()
  }),

  updateProfile: Joi.object({
    firstName: Joi.string().min(1).max(100),
    lastName: Joi.string().min(1).max(100),
    phone: Joi.string().max(20),
    dateOfBirth: Joi.date(),
    gender: Joi.string().valid('male', 'female', 'other'),
    bloodType: Joi.string().max(5),
    city: Joi.string().max(100),
    country: Joi.string().max(100),
    language: Joi.string().valid('en', 'ar')
  }),

  bookAppointment: Joi.object({
    doctorId: Joi.string().uuid().required(),
    locationId: Joi.string().uuid(),
    appointmentDate: Joi.date().required(),
    startTime: Joi.string().required(),
    appointmentType: Joi.string().max(100),
    notes: Joi.string().max(1000)
  }),

  addMedication: Joi.object({
    name: Joi.string().max(255).required(),
    dosage: Joi.string().max(100),
    frequency: Joi.string().max(100),
    prescribingDoctor: Joi.string().max(255),
    stockDoses: Joi.number().integer().min(0),
    totalDoses: Joi.number().integer().min(0),
    price: Joi.number().min(0),
    scheduleTimes: Joi.array().items(Joi.string().pattern(/^\d{2}:\d{2}$/)).max(8).default([])
  }),

  chatMessage: Joi.object({
    sessionId: Joi.string().uuid().allow(null),
    message: Joi.string().min(1).max(5000).required()
  }),

  addFamilyMember: Joi.object({
    name: Joi.string().max(255).required(),
    relationship: Joi.string().max(50).required(),
    contact: Joi.string().max(255)
  }),

  refillOrder: Joi.object({
    pharmacyId: Joi.string().uuid().required(),
    medications: Joi.array().items(Joi.string()).min(1).required()
  }),

  prescription: Joi.object({
    patientId: Joi.string().uuid().required(),
    diagnosis: Joi.string().required(),
    symptoms: Joi.string(),
    medications: Joi.array().items(Joi.object({
      name: Joi.string().required(),
      dosage: Joi.string(),
      frequency: Joi.string(),
      duration: Joi.string(),
      instructions: Joi.string()
    })).min(1).required()
  }),

  labOrder: Joi.object({
    labId: Joi.string().uuid().required(),
    tests: Joi.array().items(Joi.object({
      testName: Joi.string().required(),
      testCode: Joi.string().max(50),
      unitPrice: Joi.number().min(0)
    })).min(1).required(),
    notes: Joi.string().max(1000),
    scheduledDate: Joi.date(),
    scheduledTime: Joi.string()
  }),

  labResult: Joi.object({
    resultDate: Joi.date().required(),
    notes: Joi.string().max(2000),
    items: Joi.array().items(Joi.object({
      testName: Joi.string().required(),
      value: Joi.string().required(),
      unit: Joi.string().max(50),
      referenceRange: Joi.string().max(100),
      flag: Joi.string().valid('normal', 'high', 'low', 'critical').default('normal')
    })).min(1).required()
  }),

  labReferral: Joi.object({
    patientId: Joi.string().uuid().required(),
    labId: Joi.string().uuid().required(),
    tests: Joi.array().items(Joi.string()).min(1).required(),
    reason: Joi.string().required(),
    urgency: Joi.string().valid('normal', 'urgent', 'stat').default('normal')
  }),

  gdprConsent: Joi.object({
    consentType: Joi.string().valid('ai_data_sharing', 'marketing', 'analytics').required(),
    granted: Joi.boolean().required()
  }),

  pharmacyInventory: Joi.object({
    quantityInStock: Joi.number().integer().min(0),
    unitPrice: Joi.number().min(0),
    reorderLevel: Joi.number().integer().min(0),
    expiryDate: Joi.date().iso().allow(null, ''),
    batchNumber: Joi.string().max(64).allow(null, ''),
    supplierNotes: Joi.string().max(2000).allow(null, '')
  }).min(1),

  refillOrderStatus: Joi.object({
    status: Joi.string().valid('pending', 'processing', 'shipped', 'delivered', 'cancelled').required()
  }),

  familyMemberCreate: Joi.object({
    name: Joi.string().min(1).max(255).required(),
    relationship: Joi.string().min(1).max(50).required(),
    dateOfBirth: Joi.date().iso().allow(null, ''),
    bloodType: Joi.string().max(5).allow(null, ''),
    primaryDoctor: Joi.string().max(255).allow(null, '')
  }),

  familyInvite: Joi.object({
    contact: Joi.string().email().required(),
    relationship: Joi.string().min(1).max(50).required()
  }),

  familyInvitationToken: Joi.object({
    token: Joi.string().min(1).required()
  })
};

module.exports = { validate, schemas };
