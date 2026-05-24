'use strict';

const EventEmitter = require('events');

jest.mock('https');

function makeResendResponse(statusCode, body = '{"id":"msg_1"}') {
  const res = new EventEmitter();
  res.statusCode = statusCode;
  process.nextTick(() => {
    res.emit('data', body);
    res.emit('end');
  });
  return res;
}

function makeResendRequest() {
  const req = new EventEmitter();
  req.write = jest.fn();
  req.end = jest.fn();
  return req;
}

describe('mailer', () => {
  let sendMail;
  let initMailer;
  let mockHttps;

  beforeEach(() => {
    jest.resetModules();
    delete process.env.RESEND_API_KEY;
    delete process.env.SMTP_FROM;
    // Re-require AFTER resetModules so we share the same mock instance as mailer.js
    mockHttps = require('https');
    mockHttps.request.mockReset();
    ({ sendMail, initMailer } = require('../../utils/mailer'));
  });

  describe('initMailer', () => {
    test('warns when RESEND_API_KEY missing', () => {
      const warn = jest.spyOn(console, 'warn').mockImplementation(() => {});
      initMailer();
      expect(warn).toHaveBeenCalledWith(expect.stringContaining('RESEND_API_KEY not set'));
      warn.mockRestore();
    });

    test('does not throw when key is present', () => {
      process.env.RESEND_API_KEY = 'test-key-123';
      expect(() => initMailer()).not.toThrow();
    });
  });

  describe('sendMail — no API key (initMailer not called)', () => {
    test('returns false without making HTTP request', async () => {
      const result = await sendMail({ to: 'x@example.com', subject: 'Hi', html: '<p>Hi</p>' });
      expect(result).toBe(false);
      expect(mockHttps.request).not.toHaveBeenCalled();
    });
  });

  describe('sendMail — with API key', () => {
    beforeEach(() => {
      process.env.RESEND_API_KEY = 'resend-key-xyz';
      jest.resetModules();
      mockHttps = require('https');
      mockHttps.request.mockReset();
      ({ sendMail, initMailer } = require('../../utils/mailer'));
      initMailer();
    });

    test('returns true on 2xx response', async () => {
      const req = makeResendRequest();
      mockHttps.request.mockImplementation((_opts, cb) => { cb(makeResendResponse(200)); return req; });

      const result = await sendMail({ to: 'patient@example.com', subject: 'Test', html: '<p>Test</p>' });
      expect(result).toBe(true);
    });

    test('sends to api.resend.com /emails via POST', async () => {
      const req = makeResendRequest();
      mockHttps.request.mockImplementation((_opts, cb) => { cb(makeResendResponse(200)); return req; });

      await sendMail({ to: 'a@b.com', subject: 'S', html: '<p>H</p>' });

      const opts = mockHttps.request.mock.calls[0][0];
      expect(opts.hostname).toBe('api.resend.com');
      expect(opts.path).toBe('/emails');
      expect(opts.method).toBe('POST');
    });

    test('includes Authorization Bearer header', async () => {
      const req = makeResendRequest();
      mockHttps.request.mockImplementation((_opts, cb) => { cb(makeResendResponse(200)); return req; });

      await sendMail({ to: 'a@b.com', subject: 'S', html: '<p>H</p>' });

      const opts = mockHttps.request.mock.calls[0][0];
      expect(opts.headers['Authorization']).toBe('Bearer resend-key-xyz');
    });

    test('sends correct recipient in body — string to becomes array', async () => {
      const req = makeResendRequest();
      mockHttps.request.mockImplementation((_opts, cb) => { cb(makeResendResponse(200)); return req; });

      await sendMail({ to: 'patient@example.com', subject: 'Sub', html: '<p>body</p>' });

      const payload = JSON.parse(req.write.mock.calls[0][0]);
      expect(payload.to).toEqual(['patient@example.com']);
      expect(payload.subject).toBe('Sub');
      expect(payload.html).toBe('<p>body</p>');
    });

    test('sends correct recipient in body — array to stays array', async () => {
      const req = makeResendRequest();
      mockHttps.request.mockImplementation((_opts, cb) => { cb(makeResendResponse(200)); return req; });

      await sendMail({ to: ['a@x.com', 'b@x.com'], subject: 'S', html: '<p>h</p>' });

      const payload = JSON.parse(req.write.mock.calls[0][0]);
      expect(payload.to).toEqual(['a@x.com', 'b@x.com']);
    });

    test('uses SMTP_FROM env for from field', async () => {
      process.env.SMTP_FROM = 'custom@medime.dev';
      const req = makeResendRequest();
      mockHttps.request.mockImplementation((_opts, cb) => { cb(makeResendResponse(200)); return req; });

      await sendMail({ to: 'x@x.com', subject: 'S', html: '<p>h</p>' });

      const payload = JSON.parse(req.write.mock.calls[0][0]);
      expect(payload.from).toBe('custom@medime.dev');
    });

    test('defaults from to noreply@medime.dev when SMTP_FROM not set', async () => {
      const req = makeResendRequest();
      mockHttps.request.mockImplementation((_opts, cb) => { cb(makeResendResponse(200)); return req; });

      await sendMail({ to: 'x@x.com', subject: 'S', html: '<p>h</p>' });

      const payload = JSON.parse(req.write.mock.calls[0][0]);
      expect(payload.from).toBe('noreply@medime.dev');
    });

    test('returns false on 4xx response', async () => {
      const req = makeResendRequest();
      mockHttps.request.mockImplementation((_opts, cb) => { cb(makeResendResponse(400, '{"error":"bad request"}')); return req; });

      const result = await sendMail({ to: 'x@x.com', subject: 'S', html: '<p>h</p>' });
      expect(result).toBe(false);
    });

    test('returns false on 5xx response', async () => {
      const req = makeResendRequest();
      mockHttps.request.mockImplementation((_opts, cb) => { cb(makeResendResponse(500, 'Internal Error')); return req; });

      const result = await sendMail({ to: 'x@x.com', subject: 'S', html: '<p>h</p>' });
      expect(result).toBe(false);
    });

    test('returns false when Resend API is unreachable (ECONNREFUSED)', async () => {
      const req = makeResendRequest();
      mockHttps.request.mockImplementation(() => {
        process.nextTick(() => req.emit('error', new Error('ECONNREFUSED')));
        return req;
      });

      const result = await sendMail({ to: 'x@x.com', subject: 'S', html: '<p>h</p>' });
      expect(result).toBe(false);
    });

    test('returns false on DNS failure (ENOTFOUND)', async () => {
      const req = makeResendRequest();
      mockHttps.request.mockImplementation(() => {
        process.nextTick(() => req.emit('error', new Error('ENOTFOUND api.resend.com')));
        return req;
      });

      const result = await sendMail({ to: 'x@x.com', subject: 'S', html: '<p>h</p>' });
      expect(result).toBe(false);
    });

    test('includes text field in body when provided', async () => {
      const req = makeResendRequest();
      mockHttps.request.mockImplementation((_opts, cb) => { cb(makeResendResponse(200)); return req; });

      await sendMail({ to: 'x@x.com', subject: 'S', html: '<p>h</p>', text: 'plain text' });

      const payload = JSON.parse(req.write.mock.calls[0][0]);
      expect(payload.text).toBe('plain text');
    });
  });
});
