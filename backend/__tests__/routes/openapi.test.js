'use strict';

const spec = require('../../openapi');

describe('OpenAPI spec structure', () => {
  test('has required top-level fields', () => {
    expect(spec.openapi).toBe('3.0.3');
    expect(spec.info).toBeDefined();
    expect(spec.info.title).toBe('MediMe API');
    expect(spec.paths).toBeDefined();
    expect(spec.components).toBeDefined();
  });

  test('has bearerAuth security scheme', () => {
    const schemes = spec.components.securitySchemes;
    expect(schemes).toBeDefined();
    expect(schemes.bearerAuth).toBeDefined();
    expect(schemes.bearerAuth.type).toBe('http');
    expect(schemes.bearerAuth.scheme).toBe('bearer');
  });

  test('has at least 19 tags (one per route module)', () => {
    expect(Array.isArray(spec.tags)).toBe(true);
    expect(spec.tags.length).toBeGreaterThanOrEqual(19);
  });

  test('covers all 19 route prefixes', () => {
    const pathKeys = Object.keys(spec.paths);
    const prefixes = [
      '/api/auth/', '/api/users/', '/api/doctors', '/api/appointments',
      '/api/medications', '/api/refills', '/api/family', '/api/reports',
      '/api/chat/', '/api/notifications', '/api/admin/', '/api/pharmacy/',
      '/api/hospital/', '/api/schedule', '/api/lab/', '/api/gdpr/',
      '/api/staff', '/api/medical-history', '/api/upload'
    ];
    for (const prefix of prefixes) {
      const found = pathKeys.some(p => p.startsWith(prefix) || p === prefix.replace(/\/$/, ''));
      expect({ prefix, found }).toEqual({ prefix, found: true });
    }
  });

  test('POST /api/auth/login is marked public (security: [])', () => {
    const login = spec.paths['/api/auth/login']?.post;
    expect(login).toBeDefined();
    expect(login.security).toEqual([]);
  });

  test('POST /api/appointments/book requires auth (inherits global security)', () => {
    const book = spec.paths['/api/appointments/book']?.post;
    expect(book).toBeDefined();
    expect(book.security).toBeUndefined();
  });

  test('PUT /api/appointments/:id/complete-visit is defined', () => {
    const complete = spec.paths['/api/appointments/{id}/complete-visit']?.put;
    expect(complete).toBeDefined();
    expect(complete.requestBody).toBeDefined();
  });

  test('all $ref targets resolve within components.schemas or components.responses', () => {
    const specStr = JSON.stringify(spec);
    const refs = [...specStr.matchAll(/"\\$ref":"#\/components\/(schemas|responses)\/([^"]+)"/g)];
    for (const [, section, name] of refs) {
      const target = spec.components[section]?.[name];
      expect({ ref: `#/components/${section}/${name}`, exists: !!target })
        .toEqual({ ref: `#/components/${section}/${name}`, exists: true });
    }
  });

  test('CompleteVisitRequest schema has required diagnosis field', () => {
    const schema = spec.components.schemas.CompleteVisitRequest;
    expect(schema).toBeDefined();
    expect(schema.required).toContain('diagnosis');
  });

  test('MedicalHistoryEvent schema has correct enum values', () => {
    const schema = spec.components.schemas.MedicalHistoryEvent;
    expect(schema).toBeDefined();
    const eventTypes = schema.properties.event_type.enum;
    expect(eventTypes).toContain('appointment');
    expect(eventTypes).toContain('lab_result');
    expect(eventTypes).toContain('referral');
  });

  test('spec exports a plain object (not a class instance)', () => {
    expect(typeof spec).toBe('object');
    expect(spec).not.toBeNull();
    expect(Array.isArray(spec)).toBe(false);
  });
});
