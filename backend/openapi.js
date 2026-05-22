'use strict';

const spec = {
  openapi: '3.0.3',
  info: {
    title: 'MediMe API',
    version: '2.0.0',
    description:
      'REST API for the MediMe multi-platform medical management system.\n\n' +
      '**Auth:** JWT Bearer (short-lived access token). Refresh via `POST /api/auth/refresh`.\n\n' +
      '**Sensitive fields:** Columns with `_encrypted` suffix are AES-256-CBC encrypted at rest.',
    contact: { name: 'MediMe Engineering', email: 'eng@medime.dev' }
  },
  servers: [
    { url: 'https://api.medime.dev', description: 'Production' },
    { url: 'http://localhost:3000', description: 'Local dev' }
  ],
  tags: [
    { name: 'Auth', description: 'Registration, login, tokens, MFA, password reset' },
    { name: 'Users', description: 'User profile management' },
    { name: 'Doctors', description: 'Doctor directory and profiles' },
    { name: 'Appointments', description: 'Booking, status transitions, post-visit dispatch' },
    { name: 'Medications', description: 'Medication catalogue' },
    { name: 'Refills', description: 'Prescription refill requests' },
    { name: 'Family', description: 'Family member sub-profiles' },
    { name: 'Reports', description: 'Patient health reports and AI analysis' },
    { name: 'Chat', description: 'DoctorBot AI chat sessions' },
    { name: 'Notifications', description: 'In-app notification feed' },
    { name: 'Admin', description: 'Super-admin and sub-admin management' },
    { name: 'Pharmacy', description: 'Pharmacy inventory and prescriptions' },
    { name: 'Hospital', description: 'Hospital services and staff management' },
    { name: 'Schedule', description: 'Doctor availability slots' },
    { name: 'Lab', description: 'Lab results and referral management' },
    { name: 'GDPR', description: 'Data export and erasure (GDPR/HIPAA)' },
    { name: 'Staff', description: 'Staff account management' },
    { name: 'MedicalHistory', description: 'Patient immutable event timeline' },
    { name: 'Upload', description: 'File upload proxy to encrypted R2 storage' }
  ],
  components: {
    securitySchemes: {
      bearerAuth: {
        type: 'http',
        scheme: 'bearer',
        bearerFormat: 'JWT',
        description: 'Short-lived JWT access token. Obtain from `POST /api/auth/login`.'
      }
    },
    schemas: {
      Error: {
        type: 'object',
        required: ['error'],
        properties: { error: { type: 'string' } }
      },
      Message: {
        type: 'object',
        required: ['message'],
        properties: { message: { type: 'string' } }
      },
      UserRole: {
        type: 'string',
        enum: ['patient', 'doctor', 'admin', 'pharmacy', 'hospital', 'lab', 'staff']
      },
      User: {
        type: 'object',
        properties: {
          id: { type: 'string', format: 'uuid' },
          email: { type: 'string', format: 'email' },
          role: { $ref: '#/components/schemas/UserRole' },
          first_name: { type: 'string' },
          last_name: { type: 'string' },
          phone: { type: 'string' },
          is_verified: { type: 'boolean' },
          is_active: { type: 'boolean' },
          created_at: { type: 'string', format: 'date-time' }
        }
      },
      AuthTokens: {
        type: 'object',
        required: ['accessToken', 'refreshToken'],
        properties: {
          accessToken: { type: 'string' },
          refreshToken: { type: 'string' },
          user: { $ref: '#/components/schemas/User' }
        }
      },
      RegisterRequest: {
        type: 'object',
        required: ['email', 'password', 'firstName', 'lastName', 'role'],
        properties: {
          email: { type: 'string', format: 'email' },
          password: { type: 'string', minLength: 8 },
          firstName: { type: 'string' },
          lastName: { type: 'string' },
          role: { $ref: '#/components/schemas/UserRole' },
          phone: { type: 'string' }
        }
      },
      LoginRequest: {
        type: 'object',
        required: ['email', 'password'],
        properties: {
          email: { type: 'string', format: 'email' },
          password: { type: 'string' },
          deviceToken: { type: 'string', description: 'FCM device token for push notifications' }
        }
      },
      Doctor: {
        type: 'object',
        properties: {
          id: { type: 'string', format: 'uuid' },
          user_id: { type: 'string', format: 'uuid' },
          first_name: { type: 'string' },
          last_name: { type: 'string' },
          specialization: { type: 'string' },
          hospital_id: { type: 'string', format: 'uuid' },
          consultation_fee: { type: 'number', format: 'float' },
          rating: { type: 'number', format: 'float' },
          years_experience: { type: 'integer' },
          bio: { type: 'string' },
          is_available: { type: 'boolean' }
        }
      },
      Appointment: {
        type: 'object',
        properties: {
          id: { type: 'string', format: 'uuid' },
          appointment_number: { type: 'string', example: 'MED-04HUMQ' },
          patient_id: { type: 'string', format: 'uuid' },
          doctor_id: { type: 'string', format: 'uuid' },
          appointment_date: { type: 'string', format: 'date' },
          start_time: { type: 'string', format: 'time' },
          end_time: { type: 'string', format: 'time' },
          status: {
            type: 'string',
            enum: ['pending', 'confirmed', 'completed', 'cancelled', 'no_show']
          },
          type: { type: 'string', enum: ['in-person', 'video', 'phone'] },
          notes: { type: 'string' },
          created_at: { type: 'string', format: 'date-time' }
        }
      },
      BookAppointmentRequest: {
        type: 'object',
        required: ['doctorId', 'appointmentDate', 'startTime', 'type'],
        properties: {
          doctorId: { type: 'string', format: 'uuid' },
          appointmentDate: { type: 'string', format: 'date' },
          startTime: { type: 'string', format: 'time' },
          type: { type: 'string', enum: ['in-person', 'video', 'phone'] },
          notes: { type: 'string' },
          familyMemberId: { type: 'string', format: 'uuid' }
        }
      },
      CompleteVisitRequest: {
        type: 'object',
        required: ['diagnosis'],
        properties: {
          diagnosis: { type: 'string' },
          notes: { type: 'string' },
          nextAction: {
            type: 'string',
            enum: ['none', 'followup', 'lab', 'xray'],
            default: 'none'
          },
          followupDate: { type: 'string', format: 'date' },
          tests: { type: 'string', description: 'Comma-separated test names' },
          labType: { type: 'string', enum: ['lab', 'xray', 'mri', 'other'] }
        }
      },
      Medication: {
        type: 'object',
        properties: {
          id: { type: 'string', format: 'uuid' },
          name: { type: 'string' },
          generic_name: { type: 'string' },
          category: { type: 'string' },
          dosage_form: { type: 'string' },
          strength: { type: 'string' },
          description: { type: 'string' },
          requires_prescription: { type: 'boolean' }
        }
      },
      Notification: {
        type: 'object',
        properties: {
          id: { type: 'string', format: 'uuid' },
          user_id: { type: 'string', format: 'uuid' },
          title: { type: 'string' },
          body: { type: 'string' },
          type: { type: 'string' },
          is_read: { type: 'boolean' },
          data: { type: 'object' },
          created_at: { type: 'string', format: 'date-time' }
        }
      },
      MedicalHistoryEvent: {
        type: 'object',
        properties: {
          id: { type: 'string', format: 'uuid' },
          patient_id: { type: 'string', format: 'uuid' },
          event_type: {
            type: 'string',
            enum: ['appointment', 'lab_result', 'referral', 'prescription', 'followup']
          },
          title: { type: 'string' },
          description: { type: 'string' },
          event_date: { type: 'string', format: 'date-time' },
          metadata: { type: 'object' }
        }
      },
      Pagination: {
        type: 'object',
        properties: {
          total: { type: 'integer' },
          page: { type: 'integer' },
          limit: { type: 'integer' },
          totalPages: { type: 'integer' }
        }
      },
      ScheduleSlot: {
        type: 'object',
        properties: {
          id: { type: 'string', format: 'uuid' },
          doctor_id: { type: 'string', format: 'uuid' },
          day_of_week: { type: 'integer', minimum: 0, maximum: 6 },
          start_time: { type: 'string', format: 'time' },
          end_time: { type: 'string', format: 'time' },
          slot_duration_minutes: { type: 'integer' },
          is_available: { type: 'boolean' }
        }
      },
      FamilyMember: {
        type: 'object',
        properties: {
          id: { type: 'string', format: 'uuid' },
          user_id: { type: 'string', format: 'uuid' },
          first_name: { type: 'string' },
          last_name: { type: 'string' },
          relationship: { type: 'string' },
          date_of_birth: { type: 'string', format: 'date' },
          gender: { type: 'string', enum: ['male', 'female', 'other'] }
        }
      },
      ChatMessage: {
        type: 'object',
        properties: {
          id: { type: 'string', format: 'uuid' },
          session_id: { type: 'string', format: 'uuid' },
          role: { type: 'string', enum: ['user', 'assistant'] },
          content: { type: 'string' },
          created_at: { type: 'string', format: 'date-time' }
        }
      }
    },
    responses: {
      Unauthorized: {
        description: 'Missing or invalid JWT token',
        content: {
          'application/json': { schema: { $ref: '#/components/schemas/Error' } }
        }
      },
      Forbidden: {
        description: 'Insufficient role permissions',
        content: {
          'application/json': { schema: { $ref: '#/components/schemas/Error' } }
        }
      },
      NotFound: {
        description: 'Resource not found',
        content: {
          'application/json': { schema: { $ref: '#/components/schemas/Error' } }
        }
      },
      Conflict: {
        description: 'Conflict — e.g. double-booking or duplicate resource',
        content: {
          'application/json': { schema: { $ref: '#/components/schemas/Error' } }
        }
      },
      BadRequest: {
        description: 'Validation error or malformed request body',
        content: {
          'application/json': { schema: { $ref: '#/components/schemas/Error' } }
        }
      }
    }
  },
  security: [{ bearerAuth: [] }],
  paths: {
    // ── Auth ──────────────────────────────────────────────────────────────────
    '/api/auth/register': {
      post: {
        tags: ['Auth'],
        summary: 'Register a new user',
        security: [],
        requestBody: {
          required: true,
          content: {
            'application/json': { schema: { $ref: '#/components/schemas/RegisterRequest' } }
          }
        },
        responses: {
          201: {
            description: 'User created',
            content: {
              'application/json': { schema: { $ref: '#/components/schemas/AuthTokens' } }
            }
          },
          400: { $ref: '#/components/responses/BadRequest' },
          409: { $ref: '#/components/responses/Conflict' }
        }
      }
    },
    '/api/auth/login': {
      post: {
        tags: ['Auth'],
        summary: 'Login — returns tokens or 206 when MFA required',
        security: [],
        requestBody: {
          required: true,
          content: {
            'application/json': { schema: { $ref: '#/components/schemas/LoginRequest' } }
          }
        },
        responses: {
          200: {
            description: 'Authenticated',
            content: {
              'application/json': { schema: { $ref: '#/components/schemas/AuthTokens' } }
            }
          },
          206: {
            description: 'MFA required',
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  properties: {
                    mfaRequired: { type: 'boolean' },
                    mfaToken: { type: 'string' }
                  }
                }
              }
            }
          },
          400: { $ref: '#/components/responses/BadRequest' },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/auth/refresh': {
      post: {
        tags: ['Auth'],
        summary: 'Exchange refresh token for new access token',
        security: [],
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                required: ['refreshToken'],
                properties: { refreshToken: { type: 'string' } }
              }
            }
          }
        },
        responses: {
          200: {
            description: 'New access token',
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  properties: { accessToken: { type: 'string' } }
                }
              }
            }
          },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/auth/logout': {
      post: {
        tags: ['Auth'],
        summary: 'Invalidate refresh token',
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                properties: { refreshToken: { type: 'string' } }
              }
            }
          }
        },
        responses: {
          200: { description: 'Logged out', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } }
        }
      }
    },
    '/api/auth/verify-email': {
      post: {
        tags: ['Auth'],
        summary: 'Verify email address with token',
        security: [],
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: { type: 'object', required: ['token'], properties: { token: { type: 'string' } } }
            }
          }
        },
        responses: {
          200: { description: 'Email verified', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          400: { $ref: '#/components/responses/BadRequest' }
        }
      }
    },
    '/api/auth/forgot-password': {
      post: {
        tags: ['Auth'],
        summary: 'Request password reset email',
        security: [],
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: { type: 'object', required: ['email'], properties: { email: { type: 'string', format: 'email' } } }
            }
          }
        },
        responses: {
          200: { description: 'Reset email sent', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } }
        }
      }
    },
    '/api/auth/reset-password': {
      post: {
        tags: ['Auth'],
        summary: 'Complete password reset',
        security: [],
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                required: ['token', 'newPassword'],
                properties: {
                  token: { type: 'string' },
                  newPassword: { type: 'string', minLength: 8 }
                }
              }
            }
          }
        },
        responses: {
          200: { description: 'Password updated', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          400: { $ref: '#/components/responses/BadRequest' }
        }
      }
    },
    '/api/auth/mfa/setup': {
      post: {
        tags: ['Auth'],
        summary: 'Generate TOTP QR code for MFA setup',
        responses: {
          200: {
            description: 'TOTP setup data',
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  properties: { qrCode: { type: 'string' }, secret: { type: 'string' } }
                }
              }
            }
          },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/auth/mfa/verify': {
      post: {
        tags: ['Auth'],
        summary: 'Verify TOTP code and enable MFA',
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: { type: 'object', required: ['token'], properties: { token: { type: 'string', description: '6-digit TOTP' } } }
            }
          }
        },
        responses: {
          200: { description: 'MFA enabled', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          400: { $ref: '#/components/responses/BadRequest' },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/auth/mfa/validate': {
      post: {
        tags: ['Auth'],
        summary: 'Validate MFA during login flow',
        security: [],
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                required: ['mfaToken', 'totpCode'],
                properties: {
                  mfaToken: { type: 'string' },
                  totpCode: { type: 'string' }
                }
              }
            }
          }
        },
        responses: {
          200: { description: 'MFA validated — returns full auth tokens', content: { 'application/json': { schema: { $ref: '#/components/schemas/AuthTokens' } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },

    // ── Users ─────────────────────────────────────────────────────────────────
    '/api/users/profile': {
      get: {
        tags: ['Users'],
        summary: 'Get current user profile',
        responses: {
          200: { description: 'User profile', content: { 'application/json': { schema: { $ref: '#/components/schemas/User' } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      },
      put: {
        tags: ['Users'],
        summary: 'Update current user profile',
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                properties: {
                  firstName: { type: 'string' },
                  lastName: { type: 'string' },
                  phone: { type: 'string' },
                  dateOfBirth: { type: 'string', format: 'date' },
                  gender: { type: 'string' },
                  address: { type: 'string' }
                }
              }
            }
          }
        },
        responses: {
          200: { description: 'Updated profile', content: { 'application/json': { schema: { $ref: '#/components/schemas/User' } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/users/change-password': {
      put: {
        tags: ['Users'],
        summary: 'Change own password',
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                required: ['currentPassword', 'newPassword'],
                properties: {
                  currentPassword: { type: 'string' },
                  newPassword: { type: 'string', minLength: 8 }
                }
              }
            }
          }
        },
        responses: {
          200: { description: 'Password changed', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          400: { $ref: '#/components/responses/BadRequest' },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/users/avatar': {
      post: {
        tags: ['Users'],
        summary: 'Upload profile avatar',
        requestBody: {
          required: true,
          content: { 'multipart/form-data': { schema: { type: 'object', properties: { avatar: { type: 'string', format: 'binary' } } } } }
        },
        responses: {
          200: { description: 'Avatar URL', content: { 'application/json': { schema: { type: 'object', properties: { avatarUrl: { type: 'string' } } } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/users/{id}/profile': {
      put: {
        tags: ['Users'],
        summary: 'Update a user profile by ID (admin)',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { type: 'object', properties: { firstName: { type: 'string' }, lastName: { type: 'string' } } } } }
        },
        responses: {
          200: { description: 'Updated', content: { 'application/json': { schema: { $ref: '#/components/schemas/User' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },
    '/api/users/{id}/password': {
      put: {
        tags: ['Users'],
        summary: 'Reset a user password by ID (admin)',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { type: 'object', required: ['newPassword'], properties: { newPassword: { type: 'string', minLength: 8 } } } } }
        },
        responses: {
          200: { description: 'Password reset', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },

    // ── Doctors ───────────────────────────────────────────────────────────────
    '/api/doctors': {
      get: {
        tags: ['Doctors'],
        summary: 'List doctors with optional filters',
        security: [],
        parameters: [
          { name: 'specialization', in: 'query', schema: { type: 'string' } },
          { name: 'hospitalId', in: 'query', schema: { type: 'string', format: 'uuid' } },
          { name: 'name', in: 'query', schema: { type: 'string' } },
          { name: 'page', in: 'query', schema: { type: 'integer', default: 1 } },
          { name: 'limit', in: 'query', schema: { type: 'integer', default: 20 } }
        ],
        responses: {
          200: {
            description: 'Doctor list',
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  properties: {
                    doctors: { type: 'array', items: { $ref: '#/components/schemas/Doctor' } },
                    pagination: { $ref: '#/components/schemas/Pagination' }
                  }
                }
              }
            }
          }
        }
      }
    },
    '/api/doctors/{id}': {
      get: {
        tags: ['Doctors'],
        summary: 'Get doctor details',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Doctor', content: { 'application/json': { schema: { $ref: '#/components/schemas/Doctor' } } } },
          404: { $ref: '#/components/responses/NotFound' }
        }
      }
    },
    '/api/doctors/profile': {
      put: {
        tags: ['Doctors'],
        summary: 'Update own doctor profile (doctor role)',
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                properties: {
                  specialization: { type: 'string' },
                  consultationFee: { type: 'number' },
                  bio: { type: 'string' },
                  yearsExperience: { type: 'integer' }
                }
              }
            }
          }
        },
        responses: {
          200: { description: 'Updated', content: { 'application/json': { schema: { $ref: '#/components/schemas/Doctor' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },

    // ── Appointments ──────────────────────────────────────────────────────────
    '/api/appointments/book': {
      post: {
        tags: ['Appointments'],
        summary: 'Book an appointment (patient)',
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { $ref: '#/components/schemas/BookAppointmentRequest' } } }
        },
        responses: {
          201: { description: 'Appointment created', content: { 'application/json': { schema: { $ref: '#/components/schemas/Appointment' } } } },
          400: { $ref: '#/components/responses/BadRequest' },
          401: { $ref: '#/components/responses/Unauthorized' },
          409: { description: 'Double-booking conflict — slot taken', content: { 'application/json': { schema: { $ref: '#/components/schemas/Error' } } } }
        }
      }
    },
    '/api/appointments': {
      get: {
        tags: ['Appointments'],
        summary: 'List appointments for the authenticated user',
        parameters: [
          { name: 'status', in: 'query', schema: { type: 'string', enum: ['pending', 'confirmed', 'completed', 'cancelled', 'no_show'] } },
          { name: 'page', in: 'query', schema: { type: 'integer', default: 1 } },
          { name: 'limit', in: 'query', schema: { type: 'integer', default: 20 } }
        ],
        responses: {
          200: {
            description: 'Appointment list',
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  properties: {
                    appointments: { type: 'array', items: { $ref: '#/components/schemas/Appointment' } },
                    pagination: { $ref: '#/components/schemas/Pagination' }
                  }
                }
              }
            }
          },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/appointments/{id}': {
      get: {
        tags: ['Appointments'],
        summary: 'Get appointment by ID',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Appointment', content: { 'application/json': { schema: { $ref: '#/components/schemas/Appointment' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      },
      delete: {
        tags: ['Appointments'],
        summary: 'Cancel appointment',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Cancelled', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      }
    },
    '/api/appointments/{id}/status': {
      put: {
        tags: ['Appointments'],
        summary: 'Update appointment status (doctor/admin)',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                required: ['status'],
                properties: {
                  status: { type: 'string', enum: ['confirmed', 'cancelled', 'no_show'] }
                }
              }
            }
          }
        },
        responses: {
          200: { description: 'Updated', content: { 'application/json': { schema: { $ref: '#/components/schemas/Appointment' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      }
    },
    '/api/appointments/{id}/complete-visit': {
      put: {
        tags: ['Appointments'],
        summary: 'Complete visit — triggers post-visit dispatcher (creates medical_histories, referrals, followup_reminders, FCM)',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { $ref: '#/components/schemas/CompleteVisitRequest' } } }
        },
        responses: {
          200: { description: 'Visit completed', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          400: { $ref: '#/components/responses/BadRequest' },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      }
    },
    '/api/appointments/referrals/{id}/upload': {
      put: {
        tags: ['Appointments'],
        summary: 'Upload referral result (lab role) — updates status to uploaded, notifies patient via FCM + Socket.IO',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                required: ['resultUrl'],
                properties: {
                  resultUrl: { type: 'string', description: 'R2 object key or URL' },
                  notes: { type: 'string' }
                }
              }
            }
          }
        },
        responses: {
          200: { description: 'Uploaded', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      }
    },

    // ── Medications ───────────────────────────────────────────────────────────
    '/api/medications': {
      get: {
        tags: ['Medications'],
        summary: 'List medication catalogue',
        parameters: [
          { name: 'search', in: 'query', schema: { type: 'string' } },
          { name: 'category', in: 'query', schema: { type: 'string' } },
          { name: 'page', in: 'query', schema: { type: 'integer', default: 1 } },
          { name: 'limit', in: 'query', schema: { type: 'integer', default: 20 } }
        ],
        responses: {
          200: {
            description: 'Medication list',
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  properties: {
                    medications: { type: 'array', items: { $ref: '#/components/schemas/Medication' } },
                    pagination: { $ref: '#/components/schemas/Pagination' }
                  }
                }
              }
            }
          }
        }
      },
      post: {
        tags: ['Medications'],
        summary: 'Add medication (admin/pharmacy)',
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { $ref: '#/components/schemas/Medication' } } }
        },
        responses: {
          201: { description: 'Created', content: { 'application/json': { schema: { $ref: '#/components/schemas/Medication' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },
    '/api/medications/{id}': {
      get: {
        tags: ['Medications'],
        summary: 'Get medication by ID',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Medication', content: { 'application/json': { schema: { $ref: '#/components/schemas/Medication' } } } },
          404: { $ref: '#/components/responses/NotFound' }
        }
      },
      put: {
        tags: ['Medications'],
        summary: 'Update medication (admin/pharmacy)',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { $ref: '#/components/schemas/Medication' } } }
        },
        responses: {
          200: { description: 'Updated', content: { 'application/json': { schema: { $ref: '#/components/schemas/Medication' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      },
      delete: {
        tags: ['Medications'],
        summary: 'Delete medication (admin)',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Deleted', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },

    // ── Refills ───────────────────────────────────────────────────────────────
    '/api/refills': {
      get: {
        tags: ['Refills'],
        summary: 'List refill requests',
        parameters: [
          { name: 'status', in: 'query', schema: { type: 'string', enum: ['pending', 'approved', 'rejected', 'dispensed'] } },
          { name: 'page', in: 'query', schema: { type: 'integer', default: 1 } },
          { name: 'limit', in: 'query', schema: { type: 'integer', default: 20 } }
        ],
        responses: {
          200: { description: 'Refill list', content: { 'application/json': { schema: { type: 'object', properties: { refills: { type: 'array', items: { type: 'object' } }, pagination: { $ref: '#/components/schemas/Pagination' } } } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      },
      post: {
        tags: ['Refills'],
        summary: 'Create refill request (patient)',
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                required: ['prescriptionId'],
                properties: {
                  prescriptionId: { type: 'string', format: 'uuid' },
                  notes: { type: 'string' }
                }
              }
            }
          }
        },
        responses: {
          201: { description: 'Created', content: { 'application/json': { schema: { type: 'object' } } } },
          400: { $ref: '#/components/responses/BadRequest' },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/refills/{id}/status': {
      put: {
        tags: ['Refills'],
        summary: 'Update refill status (pharmacy)',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                required: ['status'],
                properties: { status: { type: 'string', enum: ['approved', 'rejected', 'dispensed'] }, notes: { type: 'string' } }
              }
            }
          }
        },
        responses: {
          200: { description: 'Updated', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },

    // ── Family ────────────────────────────────────────────────────────────────
    '/api/family': {
      get: {
        tags: ['Family'],
        summary: 'List family members for current patient',
        responses: {
          200: { description: 'Family members', content: { 'application/json': { schema: { type: 'array', items: { $ref: '#/components/schemas/FamilyMember' } } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      },
      post: {
        tags: ['Family'],
        summary: 'Add family member',
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { $ref: '#/components/schemas/FamilyMember' } } }
        },
        responses: {
          201: { description: 'Created', content: { 'application/json': { schema: { $ref: '#/components/schemas/FamilyMember' } } } },
          400: { $ref: '#/components/responses/BadRequest' },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/family/{id}': {
      put: {
        tags: ['Family'],
        summary: 'Update family member',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { $ref: '#/components/schemas/FamilyMember' } } }
        },
        responses: {
          200: { description: 'Updated', content: { 'application/json': { schema: { $ref: '#/components/schemas/FamilyMember' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      },
      delete: {
        tags: ['Family'],
        summary: 'Delete family member',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Deleted', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      }
    },

    // ── Reports ───────────────────────────────────────────────────────────────
    '/api/reports': {
      get: {
        tags: ['Reports'],
        summary: 'List patient health reports',
        parameters: [
          { name: 'page', in: 'query', schema: { type: 'integer', default: 1 } },
          { name: 'limit', in: 'query', schema: { type: 'integer', default: 20 } }
        ],
        responses: {
          200: { description: 'Reports', content: { 'application/json': { schema: { type: 'object' } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      },
      post: {
        tags: ['Reports'],
        summary: 'Upload health report',
        requestBody: {
          required: true,
          content: { 'multipart/form-data': { schema: { type: 'object', properties: { file: { type: 'string', format: 'binary' }, title: { type: 'string' }, reportType: { type: 'string' } } } } }
        },
        responses: {
          201: { description: 'Report uploaded', content: { 'application/json': { schema: { type: 'object', properties: { id: { type: 'string', format: 'uuid' }, downloadUrl: { type: 'string' } } } } } },
          400: { $ref: '#/components/responses/BadRequest' },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/reports/{id}': {
      get: {
        tags: ['Reports'],
        summary: 'Get report by ID (returns download URL)',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Report', content: { 'application/json': { schema: { type: 'object' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      },
      delete: {
        tags: ['Reports'],
        summary: 'Delete report',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Deleted', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      }
    },
    '/api/reports/{id}/analyze': {
      post: {
        tags: ['Reports'],
        summary: 'Analyze report with Gemini AI',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Analysis result', content: { 'application/json': { schema: { type: 'object', properties: { analysis: { type: 'string' } } } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      }
    },

    // ── Chat ──────────────────────────────────────────────────────────────────
    '/api/chat/sessions': {
      get: {
        tags: ['Chat'],
        summary: 'List DoctorBot chat sessions',
        responses: {
          200: { description: 'Sessions', content: { 'application/json': { schema: { type: 'array', items: { type: 'object', properties: { id: { type: 'string', format: 'uuid' }, title: { type: 'string' }, created_at: { type: 'string', format: 'date-time' } } } } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      },
      post: {
        tags: ['Chat'],
        summary: 'Start new chat session',
        requestBody: {
          content: { 'application/json': { schema: { type: 'object', properties: { title: { type: 'string' } } } } }
        },
        responses: {
          201: { description: 'Session created', content: { 'application/json': { schema: { type: 'object', properties: { id: { type: 'string', format: 'uuid' } } } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/chat/sessions/{id}/messages': {
      get: {
        tags: ['Chat'],
        summary: 'Get messages in session',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Messages', content: { 'application/json': { schema: { type: 'array', items: { $ref: '#/components/schemas/ChatMessage' } } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      },
      post: {
        tags: ['Chat'],
        summary: 'Send message to DoctorBot',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { type: 'object', required: ['message'], properties: { message: { type: 'string' } } } } }
        },
        responses: {
          200: { description: 'Bot reply', content: { 'application/json': { schema: { $ref: '#/components/schemas/ChatMessage' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      }
    },
    '/api/chat/sessions/{id}': {
      delete: {
        tags: ['Chat'],
        summary: 'Delete chat session',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Deleted', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      }
    },

    // ── Notifications ─────────────────────────────────────────────────────────
    '/api/notifications': {
      get: {
        tags: ['Notifications'],
        summary: 'List notifications for current user',
        parameters: [
          { name: 'unreadOnly', in: 'query', schema: { type: 'boolean' } },
          { name: 'page', in: 'query', schema: { type: 'integer', default: 1 } },
          { name: 'limit', in: 'query', schema: { type: 'integer', default: 20 } }
        ],
        responses: {
          200: {
            description: 'Notifications',
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  properties: {
                    notifications: { type: 'array', items: { $ref: '#/components/schemas/Notification' } },
                    unreadCount: { type: 'integer' },
                    pagination: { $ref: '#/components/schemas/Pagination' }
                  }
                }
              }
            }
          },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/notifications/{id}/read': {
      put: {
        tags: ['Notifications'],
        summary: 'Mark notification as read',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Marked read', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/notifications/read-all': {
      put: {
        tags: ['Notifications'],
        summary: 'Mark all notifications as read',
        responses: {
          200: { description: 'All marked read', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/notifications/device-token': {
      post: {
        tags: ['Notifications'],
        summary: 'Register or update FCM device token',
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { type: 'object', required: ['deviceToken'], properties: { deviceToken: { type: 'string' } } } } }
        },
        responses: {
          200: { description: 'Token registered', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },

    // ── Admin ─────────────────────────────────────────────────────────────────
    '/api/admin/users': {
      get: {
        tags: ['Admin'],
        summary: 'List all users (admin)',
        parameters: [
          { name: 'role', in: 'query', schema: { $ref: '#/components/schemas/UserRole' } },
          { name: 'search', in: 'query', schema: { type: 'string' } },
          { name: 'page', in: 'query', schema: { type: 'integer', default: 1 } },
          { name: 'limit', in: 'query', schema: { type: 'integer', default: 20 } }
        ],
        responses: {
          200: { description: 'Users', content: { 'application/json': { schema: { type: 'object', properties: { users: { type: 'array', items: { $ref: '#/components/schemas/User' } }, pagination: { $ref: '#/components/schemas/Pagination' } } } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },
    '/api/admin/users/{id}': {
      put: {
        tags: ['Admin'],
        summary: 'Update user (admin)',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { type: 'object', properties: { isActive: { type: 'boolean' }, role: { $ref: '#/components/schemas/UserRole' } } } } }
        },
        responses: {
          200: { description: 'Updated', content: { 'application/json': { schema: { $ref: '#/components/schemas/User' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      },
      delete: {
        tags: ['Admin'],
        summary: 'Delete user (admin)',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Deleted', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },
    '/api/admin/users/{id}/permissions': {
      put: {
        tags: ['Admin'],
        summary: 'Set sub-admin tab permissions',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                required: ['tab', 'enabled'],
                properties: { tab: { type: 'string' }, enabled: { type: 'boolean' } }
              }
            }
          }
        },
        responses: {
          200: { description: 'Permissions updated', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },
    '/api/admin/stats': {
      get: {
        tags: ['Admin'],
        summary: 'Platform-wide statistics',
        responses: {
          200: { description: 'Stats', content: { 'application/json': { schema: { type: 'object' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },
    '/api/admin/appointments': {
      get: {
        tags: ['Admin'],
        summary: 'All appointments (admin)',
        parameters: [
          { name: 'status', in: 'query', schema: { type: 'string' } },
          { name: 'page', in: 'query', schema: { type: 'integer', default: 1 } },
          { name: 'limit', in: 'query', schema: { type: 'integer', default: 20 } }
        ],
        responses: {
          200: { description: 'Appointments', content: { 'application/json': { schema: { type: 'object' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },

    // ── Pharmacy ──────────────────────────────────────────────────────────────
    '/api/pharmacy/inventory': {
      get: {
        tags: ['Pharmacy'],
        summary: 'Get pharmacy inventory',
        responses: {
          200: { description: 'Inventory', content: { 'application/json': { schema: { type: 'array', items: { type: 'object' } } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      },
      post: {
        tags: ['Pharmacy'],
        summary: 'Add inventory item',
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { type: 'object', required: ['medicationId', 'quantity', 'price'], properties: { medicationId: { type: 'string', format: 'uuid' }, quantity: { type: 'integer' }, price: { type: 'number' }, expiryDate: { type: 'string', format: 'date' } } } } }
        },
        responses: {
          201: { description: 'Added', content: { 'application/json': { schema: { type: 'object' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },
    '/api/pharmacy/prescriptions': {
      get: {
        tags: ['Pharmacy'],
        summary: 'List prescriptions awaiting dispensing',
        responses: {
          200: { description: 'Prescriptions', content: { 'application/json': { schema: { type: 'array', items: { type: 'object' } } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },

    // ── Hospital ──────────────────────────────────────────────────────────────
    '/api/hospital/services': {
      get: {
        tags: ['Hospital'],
        summary: 'List hospital services',
        responses: {
          200: { description: 'Services', content: { 'application/json': { schema: { type: 'array', items: { type: 'object' } } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      },
      post: {
        tags: ['Hospital'],
        summary: 'Add service (hospital admin)',
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { type: 'object', required: ['name', 'description'], properties: { name: { type: 'string' }, description: { type: 'string' }, price: { type: 'number' } } } } }
        },
        responses: {
          201: { description: 'Created', content: { 'application/json': { schema: { type: 'object' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },
    '/api/hospital/staff': {
      get: {
        tags: ['Hospital'],
        summary: 'List hospital staff',
        responses: {
          200: { description: 'Staff', content: { 'application/json': { schema: { type: 'array', items: { $ref: '#/components/schemas/User' } } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },

    // ── Schedule ──────────────────────────────────────────────────────────────
    '/api/schedule': {
      get: {
        tags: ['Schedule'],
        summary: 'Get own schedule (doctor) or query by doctorId',
        parameters: [
          { name: 'doctorId', in: 'query', schema: { type: 'string', format: 'uuid' } },
          { name: 'date', in: 'query', schema: { type: 'string', format: 'date' } }
        ],
        responses: {
          200: { description: 'Schedule slots', content: { 'application/json': { schema: { type: 'array', items: { $ref: '#/components/schemas/ScheduleSlot' } } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      },
      post: {
        tags: ['Schedule'],
        summary: 'Create schedule slot (doctor)',
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { $ref: '#/components/schemas/ScheduleSlot' } } }
        },
        responses: {
          201: { description: 'Slot created', content: { 'application/json': { schema: { $ref: '#/components/schemas/ScheduleSlot' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },
    '/api/schedule/{id}': {
      put: {
        tags: ['Schedule'],
        summary: 'Update schedule slot',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { $ref: '#/components/schemas/ScheduleSlot' } } }
        },
        responses: {
          200: { description: 'Updated', content: { 'application/json': { schema: { $ref: '#/components/schemas/ScheduleSlot' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      },
      delete: {
        tags: ['Schedule'],
        summary: 'Delete schedule slot',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Deleted', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },
    '/api/schedule/available-slots': {
      get: {
        tags: ['Schedule'],
        summary: 'Get available booking slots for a doctor on a date',
        parameters: [
          { name: 'doctorId', in: 'query', required: true, schema: { type: 'string', format: 'uuid' } },
          { name: 'date', in: 'query', required: true, schema: { type: 'string', format: 'date' } }
        ],
        responses: {
          200: {
            description: 'Available slots',
            content: {
              'application/json': {
                schema: { type: 'array', items: { type: 'object', properties: { startTime: { type: 'string', format: 'time' }, endTime: { type: 'string', format: 'time' } } } }
              }
            }
          }
        }
      }
    },

    // ── Lab ───────────────────────────────────────────────────────────────────
    '/api/lab/results': {
      get: {
        tags: ['Lab'],
        summary: 'List lab results (patient sees own; lab sees all)',
        parameters: [
          { name: 'patientId', in: 'query', schema: { type: 'string', format: 'uuid' } },
          { name: 'page', in: 'query', schema: { type: 'integer', default: 1 } },
          { name: 'limit', in: 'query', schema: { type: 'integer', default: 20 } }
        ],
        responses: {
          200: { description: 'Results', content: { 'application/json': { schema: { type: 'object' } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      },
      post: {
        tags: ['Lab'],
        summary: 'Upload lab result (lab role)',
        requestBody: {
          required: true,
          content: { 'multipart/form-data': { schema: { type: 'object', properties: { file: { type: 'string', format: 'binary' }, patientId: { type: 'string', format: 'uuid' }, testType: { type: 'string' }, notes: { type: 'string' } } } } }
        },
        responses: {
          201: { description: 'Uploaded', content: { 'application/json': { schema: { type: 'object' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },
    '/api/lab/referrals': {
      get: {
        tags: ['Lab'],
        summary: 'List pending referrals for this lab',
        responses: {
          200: { description: 'Referrals', content: { 'application/json': { schema: { type: 'array', items: { type: 'object' } } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },

    // ── GDPR ──────────────────────────────────────────────────────────────────
    '/api/gdpr/export': {
      get: {
        tags: ['GDPR'],
        summary: 'Export all personal data (patient)',
        responses: {
          200: { description: 'Data export JSON', content: { 'application/json': { schema: { type: 'object' } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/gdpr/delete': {
      delete: {
        tags: ['GDPR'],
        summary: 'Request account erasure (patient)',
        responses: {
          200: { description: 'Erasure scheduled', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/gdpr/consent': {
      post: {
        tags: ['GDPR'],
        summary: 'Record consent decision',
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { type: 'object', required: ['type', 'granted'], properties: { type: { type: 'string' }, granted: { type: 'boolean' } } } } }
        },
        responses: {
          200: { description: 'Consent recorded', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },

    // ── Staff ─────────────────────────────────────────────────────────────────
    '/api/staff': {
      get: {
        tags: ['Staff'],
        summary: 'List staff accounts (hospital/admin)',
        parameters: [
          { name: 'hospitalId', in: 'query', schema: { type: 'string', format: 'uuid' } },
          { name: 'page', in: 'query', schema: { type: 'integer', default: 1 } },
          { name: 'limit', in: 'query', schema: { type: 'integer', default: 20 } }
        ],
        responses: {
          200: { description: 'Staff list', content: { 'application/json': { schema: { type: 'object' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      },
      post: {
        tags: ['Staff'],
        summary: 'Create staff account (hospital/admin)',
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { type: 'object', required: ['email', 'firstName', 'lastName', 'hospitalId'], properties: { email: { type: 'string', format: 'email' }, firstName: { type: 'string' }, lastName: { type: 'string' }, hospitalId: { type: 'string', format: 'uuid' }, department: { type: 'string' } } } } }
        },
        responses: {
          201: { description: 'Created', content: { 'application/json': { schema: { $ref: '#/components/schemas/User' } } } },
          400: { $ref: '#/components/responses/BadRequest' },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },
    '/api/staff/{id}': {
      put: {
        tags: ['Staff'],
        summary: 'Update staff account',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        requestBody: {
          required: true,
          content: { 'application/json': { schema: { type: 'object', properties: { isActive: { type: 'boolean' }, department: { type: 'string' } } } } }
        },
        responses: {
          200: { description: 'Updated', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      },
      delete: {
        tags: ['Staff'],
        summary: 'Delete staff account',
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', format: 'uuid' } }],
        responses: {
          200: { description: 'Deleted', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },

    // ── Medical History ───────────────────────────────────────────────────────
    '/api/medical-history': {
      get: {
        tags: ['MedicalHistory'],
        summary: 'Get patient immutable event timeline',
        parameters: [
          { name: 'eventType', in: 'query', schema: { type: 'string', enum: ['appointment', 'lab_result', 'referral', 'prescription', 'followup'] } },
          { name: 'page', in: 'query', schema: { type: 'integer', default: 1 } },
          { name: 'limit', in: 'query', schema: { type: 'integer', default: 20 } }
        ],
        responses: {
          200: {
            description: 'Event timeline',
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  properties: {
                    events: { type: 'array', items: { $ref: '#/components/schemas/MedicalHistoryEvent' } },
                    pagination: { $ref: '#/components/schemas/Pagination' }
                  }
                }
              }
            }
          },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },

    // ── Upload ────────────────────────────────────────────────────────────────
    '/api/upload': {
      post: {
        tags: ['Upload'],
        summary: 'Upload file to AES-256-CBC encrypted R2 storage',
        requestBody: {
          required: true,
          content: { 'multipart/form-data': { schema: { type: 'object', required: ['file'], properties: { file: { type: 'string', format: 'binary' }, folder: { type: 'string', description: 'Target folder prefix in R2' } } } } }
        },
        responses: {
          200: {
            description: 'Upload result',
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  properties: {
                    key: { type: 'string', description: 'R2 object key' },
                    downloadUrl: { type: 'string' }
                  }
                }
              }
            }
          },
          400: { $ref: '#/components/responses/BadRequest' },
          401: { $ref: '#/components/responses/Unauthorized' }
        }
      }
    },
    '/api/upload/{key}': {
      get: {
        tags: ['Upload'],
        summary: 'Get signed download URL for a stored file',
        parameters: [{ name: 'key', in: 'path', required: true, schema: { type: 'string' }, description: 'R2 object key (URL-encoded)' }],
        responses: {
          200: { description: 'Download URL', content: { 'application/json': { schema: { type: 'object', properties: { downloadUrl: { type: 'string' } } } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          404: { $ref: '#/components/responses/NotFound' }
        }
      },
      delete: {
        tags: ['Upload'],
        summary: 'Delete file from R2 storage',
        parameters: [{ name: 'key', in: 'path', required: true, schema: { type: 'string' } }],
        responses: {
          200: { description: 'Deleted', content: { 'application/json': { schema: { $ref: '#/components/schemas/Message' } } } },
          401: { $ref: '#/components/responses/Unauthorized' },
          403: { $ref: '#/components/responses/Forbidden' }
        }
      }
    },

    // ── Health ────────────────────────────────────────────────────────────────
    '/api/health': {
      get: {
        tags: [],
        summary: 'Health check',
        security: [],
        responses: {
          200: {
            description: 'OK',
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  properties: {
                    status: { type: 'string', example: 'ok' },
                    timestamp: { type: 'string', format: 'date-time' },
                    version: { type: 'string', example: '2.0.0' }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
};

module.exports = spec;
