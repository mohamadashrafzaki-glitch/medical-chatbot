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
    req.query = _deepStrip(req.query);
    req.params = _deepStrip(req.params);
    const { error, value } = schema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (!error) req.body = value;
    if (error) {
      const errors = error.details.map(d => ({ field: d.path.join('.'), message: d.message }));
      return res.status(400).json({ error: 'Validation failed', details: errors });
    }
    next();
  };
};

const validateQuery = (schema) => {
  return (req, res, next) => {
    req.query = _deepStrip(req.query);
    const { error, value } = schema.validate(req.query, { abortEarly: false, stripUnknown: true });
    if (error) {
      const errors = error.details.map(d => ({ field: d.path.join('.'), message: d.message }));
      return res.status(400).json({ error: 'Validation failed', details: errors });
    }
    req.query = value;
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
    phone: Joi.string().max(20).allow(null, ''),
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
    availableServices: Joi.array().items(Joi.string().max(100)).max(50).default([]),
    // Patient profile fields. dateOfBirth must be a strict ISO calendar date
    // (YYYY-MM-DD) — reject DD/MM and impossible dates, never coerce.
    gender: Joi.string().valid('male', 'female', 'other').allow(null, ''),
    biologicalSex: Joi.string().valid('male', 'female', 'intersex', 'undisclosed', 'other').allow(null, ''),
    dateOfBirth: Joi.string().pattern(/^\d{4}-\d{2}-\d{2}$/).allow(null, '')
      .messages({ 'string.pattern.base': 'dateOfBirth must be ISO 8601 (YYYY-MM-DD)' }),
    bloodType: Joi.string().max(5).allow(null, ''),
    city: Joi.string().max(100).allow(null, ''),
    country: Joi.string().max(100).allow(null, ''),
    maritalStatus: Joi.string().valid('single', 'married', 'divorced', 'widowed').allow(null, ''),
    chronicDiseases: Joi.string().max(2000).allow(null, ''),
    previousOperations: Joi.string().max(2000).allow(null, ''),
    transplants: Joi.string().max(2000).allow(null, ''),
    organDonor: Joi.boolean(),
    // National ID — encrypted at the app layer. Accept the preferred `nationalId`
    // key plus the legacy `national_id_number` key used by patient-registration.
    nationalId: Joi.string().max(50).allow(null, ''),
    national_id_number: Joi.string().max(50).allow(null, ''),
    idType: Joi.string().valid('national_id', 'ssn', 'passport').allow(null, ''),
    // Emergency contact
    emergencyContactName: Joi.string().max(200).allow(null, ''),
    emergencyContactPhone: Joi.string().max(30).allow(null, ''),
    emergencyContactRelationship: Joi.string().max(100).allow(null, ''),
    // Allergies — encrypted at the app layer.
    allergies: Joi.string().max(2000).allow(null, '')
  }),

  login: Joi.object({
    email: Joi.string().email().required(),
    password: Joi.string().required()
  }),

  updateProfile: Joi.object({
    firstName: Joi.string().min(1).max(100).allow(''),
    lastName: Joi.string().min(1).max(100).allow(''),
    phone: Joi.string().max(20).allow(null, ''),
    dateOfBirth: Joi.date().allow(null, ''),
    gender: Joi.string().valid('male', 'female', 'other').allow(null, ''),
    bloodType: Joi.string().max(5).allow(null, ''),
    city: Joi.string().max(100).allow(null, ''),
    country: Joi.string().max(100).allow(null, ''),
    language: Joi.string().valid('en', 'ar'),
    maritalStatus: Joi.string().valid('single', 'married', 'divorced', 'widowed').allow(''),
    allergies: Joi.string().max(2000).allow(null, ''),
    chronicDiseases: Joi.string().max(2000).allow(null, ''),
    previousOperations: Joi.string().max(2000).allow(null, ''),
    transplants: Joi.string().max(2000).allow(null, ''),
    organDonor: Joi.boolean(),
    emergencyContactName: Joi.string().max(255).allow(null, ''),
    emergencyContactRelationship: Joi.string().max(100).allow(null, ''),
    emergencyContactPhone: Joi.string().max(30).allow(null, ''),
    // National ID — `nationalId` is the canonical key. The legacy `nationalIdNumber`
    // key is kept accepted for back-compat; a canonical `nationalId` is renamed into
    // `nationalIdNumber` (override) so the handler's nationalIdNumber read works for
    // both without editing the handler. Aliases are mutually overriding, not merged.
    nationalIdNumber: Joi.string().trim().max(50).allow(null, ''),
    idType: Joi.string().valid('national_id', 'ssn').allow(null, ''),
    requireJoinNow: Joi.boolean(),
  }).rename('nationalId', 'nationalIdNumber', { ignoreUndefined: true, override: true }),

  bookAppointment: Joi.object({
    doctorId: Joi.string().uuid().required(),
    locationId: Joi.string().uuid(),
    appointmentDate: Joi.date().required(),
    startTime: Joi.string().required(),
    appointmentType: Joi.string().max(100).allow(null, ''),
    notes: Joi.string().max(1000).allow(null, ''),
    chatSessionId: Joi.string().uuid().optional().allow(null)
  }),

  addMedication: Joi.object({
    name: Joi.string().max(255).required(),
    dosage: Joi.string().max(100).allow(null, ''),
    frequency: Joi.string().max(100).allow(null, ''),
    prescribingDoctor: Joi.string().max(255).allow(null, ''),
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
    contact: Joi.string().max(255).allow(null, '')
  }),

  refillOrder: Joi.object({
    pharmacyId: Joi.string().uuid().required(),
    medications: Joi.array().items(Joi.string()).min(1).required()
  }),

  prescription: Joi.object({
    patientId: Joi.string().uuid().required(),
    diagnosis: Joi.string().required(),
    symptoms: Joi.string().allow(null, ''),
    medications: Joi.array().items(Joi.object({
      name: Joi.string().required(),
      dosage: Joi.string().allow(null, ''),
      frequency: Joi.string().allow(null, ''),
      duration: Joi.string().allow(null, ''),
      instructions: Joi.string().allow(null, '')
    })).min(1).required()
  }),

  labOrder: Joi.object({
    labId: Joi.string().uuid().required(),
    tests: Joi.array().items(Joi.object({
      testName: Joi.string().required(),
      testCode: Joi.string().max(50).allow(null, ''),
      unitPrice: Joi.number().min(0)
    })).min(1).required(),
    notes: Joi.string().max(1000).allow(null, ''),
    scheduledDate: Joi.date(),
    scheduledTime: Joi.string().allow(null, '')
  }),

  labResult: Joi.object({
    resultDate: Joi.date().required(),
    notes: Joi.string().max(2000).allow(null, ''),
    fileUrl: Joi.string().max(2048).allow(null, ''),
    items: Joi.array().items(Joi.object({
      testName: Joi.string().required(),
      value: Joi.string().required(),
      unit: Joi.string().max(50).allow(null, ''),
      referenceRange: Joi.string().max(100).allow(null, ''),
      flag: Joi.string().valid('normal', 'high', 'low', 'critical').default('normal')
    })).default([])
  }).custom((v, helpers) => {
    const hasFile = v.fileUrl && v.fileUrl.trim();
    const hasItems = Array.isArray(v.items) && v.items.length > 0;
    if (!hasFile && !hasItems) {
      return helpers.message('Provide a result file or at least one test item');
    }
    return v;
  }),

  labReferral: Joi.object({
    patientId: Joi.string().uuid().required(),
    labId: Joi.string().uuid().required(),
    tests: Joi.array().items(Joi.string()).min(1).required(),
    reason: Joi.string().required(),
    urgency: Joi.string().valid('normal', 'urgent', 'stat').default('normal')
  }),

  // PUT /api/medical-history/referrals/:id/destination
  referralDestination: Joi.object({
    labId: Joi.string().uuid().required()
  }),

  gdprConsent: Joi.object({
    consentType: Joi.string().valid('ai_data_sharing', 'marketing', 'analytics').required(),
    granted: Joi.boolean().required()
  }),

  cookieConsent: Joi.object({
    categories_accepted: Joi.array().items(Joi.string().max(100)).min(1).required()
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
  }),

  // POST /api/users/insurance
  insurance: Joi.object({
    provider: Joi.string().min(1).max(255).required(),
    memberId: Joi.string().max(100).required(),
    coveragePercentage: Joi.number().min(0).max(100).default(0)
  }),

  // PUT /api/users/insurance/:id
  updateInsurance: Joi.object({
    provider: Joi.string().min(1).max(255),
    memberId: Joi.string().min(1).max(100),
    coveragePercentage: Joi.number().min(0).max(100),
    isPrimary: Joi.boolean(),
  }),

  // PUT /api/users/change-password
  changePassword: Joi.object({
    currentPassword: Joi.string().required(),
    newPassword: Joi.string().min(8).max(128).required()
  }),

  // PUT /api/users/fcm-token
  fcmToken: Joi.object({
    fcmToken: Joi.string().min(1).max(4096).required(),
    deviceId: Joi.string().max(128).allow(null, '')
  }),

  // POST /api/schedule
  scheduleItem: Joi.object({
    itemDate: Joi.date().iso().required(),
    itemTime: Joi.string().pattern(/^\d{2}:\d{2}(:\d{2})?$/).required(),
    itemType: Joi.string().valid('appointment', 'medication', 'lab', 'reminder', 'other').required(),
    title: Joi.string().min(1).max(255).required(),
    detail: Joi.string().max(500).allow(null, ''),
    notes: Joi.string().max(2000).allow(null, ''),
    instructions: Joi.string().max(2000).allow(null, ''),
    location: Joi.string().max(255).allow(null, ''),
    doctorName: Joi.string().max(255).allow(null, ''),
    facility: Joi.string().max(255).allow(null, ''),
    department: Joi.string().max(255).allow(null, ''),
    iconName: Joi.string().max(64).allow(null, ''),
    colorClass: Joi.string().max(64).allow(null, ''),
    textColorClass: Joi.string().max(64).allow(null, '')
  }),

  // POST /api/staff/team & POST /api/admin/entity-staff
  staffCreate: Joi.object({
    staffName: Joi.string().min(1).max(255).required(),
    staffEmail: Joi.string().email().required(),
    roleName: Joi.string().min(1).max(100).required(),
    permissions: Joi.array().items(Joi.string().max(100)).default([]),
    notes: Joi.string().max(1000).allow(null, ''),
    // admin route only
    entityUserId: Joi.string().uuid()
  }),

  // PUT /api/staff/team/:staffId
  staffUpdate: Joi.object({
    staffName: Joi.string().min(1).max(255).required(),
    roleName: Joi.string().min(1).max(100).required(),
    permissions: Joi.array().items(Joi.string().max(100)).default([]),
    notes: Joi.string().max(1000).allow(null, ''),
    isActive: Joi.boolean()
  }),

  // PUT /api/staff/me/password
  staffPassword: Joi.object({
    newPassword: Joi.string().min(8).max(128).required()
  }),

  // POST /api/admin/create-user
  adminCreateUser: Joi.object({
    email: Joi.string().email().required(),
    role: Joi.string().valid('doctor', 'hospital', 'pharmacy', 'lab', 'admin', 'patient').required(),
    firstName: Joi.string().min(1).max(100).required(),
    lastName: Joi.string().min(1).max(100).required(),
    phone: Joi.string().max(20).allow(null, ''),
    // doctor
    specialization: Joi.string().max(100).allow(null, ''),
    bio: Joi.string().max(2000).allow(null, ''),
    experienceYears: Joi.number().integer().min(0).allow(null),
    consultationPrice: Joi.number().min(0).allow(null),
    licenseNumber: Joi.string().max(100).allow(null, ''),
    licenseExpiresAt: Joi.date().iso().allow(null, ''),
    // hospital / pharmacy / lab
    entityName: Joi.string().max(255).allow(null, ''),
    address: Joi.string().max(500).allow(null, ''),
    city: Joi.string().max(100).allow(null, ''),
    country: Joi.string().max(100).allow(null, ''),
    entityPhone: Joi.string().max(20).allow(null, ''),
    // pharmacy-specific
    deliveryAvailable: Joi.boolean().allow(null),
    deliveryFee: Joi.number().min(0).allow(null),
    deliveryTime: Joi.string().max(100).allow(null, ''),
    // lab-specific
    description: Joi.string().max(2000).allow(null, ''),
    availableServices: Joi.array().items(Joi.string().max(100)).max(50).default([]),
    // patient-specific
    dateOfBirth: Joi.date().iso().allow(null, ''),
    gender: Joi.string().valid('male', 'female', 'other').allow(null, ''),
    bloodType: Joi.string().max(5).allow(null, ''),
    // subscription
    subscriptionTier: Joi.string().valid('basic', 'premium', 'enterprise').allow(null)
  }),

  // PUT /api/admin/users/:id/password
  adminResetPassword: Joi.object({
    newPassword: Joi.string().min(8).max(128).required()
  }),

  // PUT /api/admin/users/:id/profile
  adminUpdateProfile: Joi.object({
    firstName: Joi.string().min(1).max(100).allow(null, ''),
    lastName: Joi.string().min(1).max(100).allow(null, ''),
    phone: Joi.string().max(20).allow(null, ''),
    dateOfBirth: Joi.date().iso().allow(null, ''),
    gender: Joi.string().valid('male', 'female', 'other').allow(null, ''),
    bloodType: Joi.string().max(5).allow(null, ''),
    city: Joi.string().max(100).allow(null, ''),
    country: Joi.string().max(100).allow(null, ''),
    allergies: Joi.string().max(2000).allow(null, ''),
    chronicDiseases: Joi.string().max(2000).allow(null, ''),
    previousOperations: Joi.string().max(2000).allow(null, ''),
    transplants: Joi.string().max(2000).allow(null, '')
  }),

  // PUT /api/admin/users/:id/permissions
  adminPermission: Joi.object({
    tab: Joi.string().min(1).max(100).required(),
    enabled: Joi.boolean().required()
  }),

  // POST /api/admin/subscriptions/activate
  subscriptionActivate: Joi.object({
    userId: Joi.string().uuid().required(),
    tier: Joi.string().valid('basic', 'premium', 'enterprise').required(),
    features: Joi.alternatives().try(
      Joi.array().items(Joi.string()),
      Joi.object()
    ).allow(null),
    monthlyPrice: Joi.number().min(0).allow(null),
    price: Joi.number().min(0).allow(null),
    expiresAt: Joi.date().iso().allow(null, '')
  }),

  // PUT /api/admin/subscriptions/:id
  subscriptionUpdate: Joi.object({
    tier: Joi.string().valid('basic', 'premium', 'enterprise').required(),
    features: Joi.alternatives().try(
      Joi.array().items(Joi.string()),
      Joi.object()
    ).allow(null),
    monthlyPrice: Joi.number().min(0).allow(null)
  }),

  // PUT /api/admin/verify-license/:userId
  verifyLicense: Joi.object({
    status: Joi.string().valid('verified', 'rejected', 'pending').required(),
    entityType: Joi.string().valid('doctor', 'hospital', 'pharmacy', 'lab').required(),
    licenseExpiresAt: Joi.date().iso().allow(null, '')
  }),

  // PUT /api/admin/appointments/:id
  adminUpdateAppointment: Joi.object({
    status: Joi.string().valid('confirmed', 'completed', 'cancelled', 'no_show', 'pending'),
    appointmentDate: Joi.date().iso(),
    startTime: Joi.string().pattern(/^\d{2}:\d{2}(:\d{2})?$/),
    appointmentType: Joi.string().max(100).allow(null, ''),
    notes: Joi.string().max(1000).allow(null, '')
  }).min(1),

  // PUT /api/admin/lab-orders/:id/status
  labOrderStatus: Joi.object({
    status: Joi.string().valid('pending', 'sample_collected', 'processing', 'results_ready', 'delivered', 'cancelled').required()
  }),

  // POST /api/crm/contacts
  crmContact: Joi.object({
    full_name: Joi.string().min(1).max(255).required(),
    phone: Joi.string().max(30).allow(null, ''),
    email: Joi.string().email().allow(null, ''),
    pipeline_stage: Joi.string().max(100).allow(null, ''),
    tags: Joi.array().items(Joi.string().max(100)).max(20).default([]),
    notes: Joi.string().max(2000).allow(null, ''),
    app_user_id: Joi.string().uuid().allow(null)
  }),

  // POST /api/crm/contacts/:id/interactions
  crmInteraction: Joi.object({
    type: Joi.string().valid('call', 'message', 'visit', 'note', 'revenue').required(),
    notes: Joi.string().max(2000).allow(null, ''),
    metadata: Joi.object().default({})
  }),

  // POST /api/crm/tasks
  crmTask: Joi.object({
    contact_id: Joi.string().uuid().required(),
    title: Joi.string().min(1).max(255).required(),
    due_at: Joi.date().iso().allow(null, ''),
    priority: Joi.string().valid('low', 'medium', 'high').default('medium')
  }),

  // PUT /api/crm/tasks/:id
  crmTaskUpdate: Joi.object({
    title: Joi.string().min(1).max(255),
    due_at: Joi.date().iso().allow(null, ''),
    priority: Joi.string().valid('low', 'medium', 'high'),
    done: Joi.boolean()
  }).min(1),

  // PUT /api/appointments/referrals/:id/upload
  referralUpload: Joi.object({
    resultsPayloadUrl: Joi.string().max(2048).required(),
    notes: Joi.string().max(2000).allow(null, '')
  }),

  // PUT /api/appointments/:id/status
  appointmentStatus: Joi.object({
    status: Joi.string().valid('confirmed', 'completed', 'no_show').required()
  }),

  // PUT /api/appointments/:id/set-time — doctor/staff assign a time to a time-less appointment (e.g. follow-up)
  setAppointmentTime: Joi.object({
    startTime: Joi.string().pattern(/^\d{2}:\d{2}(:\d{2})?$/).required(),
    appointmentDate: Joi.date().iso(),
    notes: Joi.string().max(1000).allow(null, '')
  }),

  // PUT /api/appointments/:id/complete-visit
  completeVisit: Joi.object({
    nextAction: Joi.string().valid('none', 'followup', 'lab', 'xray').default('none'),
    diagnosis: Joi.string().allow('').max(1000),
    // Legacy single-referral fields (kept as optional fallback)
    labId: Joi.string().uuid().allow(null, ''),
    tests: Joi.array().items(Joi.string().max(255)),
    xrayType: Joi.string().max(100).allow(null, ''),
    referralNotes: Joi.string().allow('').max(1000),
    followupDate: Joi.string().isoDate(),
    // Multi-referral payload (preferred): up to 8 referrals per visit
    referrals: Joi.array().items(Joi.object({
      type: Joi.string().valid('lab', 'xray', 'mri', 'other').required(),
      labId: Joi.string().uuid().allow(null, ''),
      tests: Joi.array().items(Joi.string().max(255)).default([]),
      labType: Joi.string().max(100).allow(null, ''),
      notes: Joi.string().allow('').max(1000)
    })).max(8).default([]),
    // Prescriptions written at visit completion. Each drug fans out to a
    // prescriptions/prescription_items pair, a patient-linked medications row,
    // and a medical_histories prescription event.
    medications: Joi.array().items(Joi.object({
      name: Joi.string().max(255).required(),
      dosage: Joi.string().max(100).allow('', null),
      frequency: Joi.string().max(100).allow('', null),
      duration: Joi.string().max(100).allow('', null),
      instructions: Joi.string().max(2000).allow('', null),
      price: Joi.number().min(0).allow(null)
    })).max(50).default([])
  }),

  // GET /api/appointments query params
  listAppointments: Joi.object({
    status: Joi.string().valid('pending', 'confirmed', 'completed', 'cancelled', 'no_show'),
    from: Joi.string().isoDate(),
    to: Joi.string().isoDate(),
    limit: Joi.number().integer().min(1).max(100),
    upcoming: Joi.string().valid('true', 'false'),
    view: Joi.string().valid('patient')
  }),

  // PUT /api/medications/:id
  medicationUpdate: Joi.object({
    stockDoses: Joi.number().integer().min(0).allow(null),
    totalDoses: Joi.number().integer().min(0).allow(null)
  }).min(1),

  // POST /api/doctors/availability
  doctorAvailability: Joi.object({
    dayOfWeek: Joi.number().integer().min(0).max(6).required(),
    startTime: Joi.string().pattern(/^\d{2}:\d{2}(:\d{2})?$/).required(),
    endTime: Joi.string().pattern(/^\d{2}:\d{2}(:\d{2})?$/).required(),
    slotDurationMinutes: Joi.number().integer().valid(15, 20, 30, 45, 60).default(30),
  }),

  // PUT /api/doctors/availability/:availId
  updateDoctorAvailability: Joi.object({
    startTime: Joi.string().pattern(/^\d{2}:\d{2}(:\d{2})?$/),
    endTime: Joi.string().pattern(/^\d{2}:\d{2}(:\d{2})?$/),
    slotDurationMinutes: Joi.number().integer().valid(15, 20, 30, 45, 60),
    isActive: Joi.boolean(),
  }).min(1),
};

const registrationSchemas = {
  step1: Joi.object({
    first_name: Joi.string().trim().min(1).max(100).required(),
    last_name:  Joi.string().trim().min(1).max(100).required(),
    email:      Joi.string().email().max(254).required(),
    password:   Joi.string().min(8).max(128).required(),
  }),
  verifyOtp: Joi.object({
    otp: Joi.string().length(6).pattern(/^\d+$/).required(),
  }),
  step2: Joi.object({
    date_of_birth:      Joi.string().isoDate().required(),
    biological_sex:     Joi.string().valid('male','female','other','prefer_not_to_say').required(),
    phone_number:       Joi.string().trim().max(30).required(),
    national_id_number: Joi.string().trim().max(50).required(),
    id_type:            Joi.string().valid('national_id', 'ssn').required(),
  }),
  step3: Joi.object({
    street_address:                 Joi.string().trim().max(255).required(),
    city:                           Joi.string().trim().max(100).required(),
    governorate_or_state:           Joi.string().trim().max(100).required(),
    emergency_contact_name:         Joi.string().trim().max(100).required(),
    emergency_contact_relationship: Joi.string().trim().max(100).required(),
    emergency_contact_phone:        Joi.string().trim().max(30).required(),
  }),
  step4: Joi.object({
    chronic_conditions:  Joi.array().items(Joi.string()).default([]),
    known_allergies:     Joi.array().items(Joi.string()).default([]),
    current_medications: Joi.array().items(Joi.string()).default([]),
    blood_type:          Joi.string().valid('A+','A-','B+','B-','AB+','AB-','O+','O-','unknown').allow(null,'').default(null),
  }),
};

module.exports = { validate, validateQuery, schemas, registrationSchemas };
