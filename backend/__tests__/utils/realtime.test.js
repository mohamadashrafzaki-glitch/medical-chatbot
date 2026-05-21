'use strict';

const { emitToUser } = require('../../utils/realtime');

describe('emitToUser', () => {
  function makeApp(io) {
    return { get: (key) => (key === 'io' ? io : undefined) };
  }

  test('emits to correct user room when io is attached', () => {
    const emit = jest.fn();
    const to = jest.fn().mockReturnValue({ emit });
    const app = makeApp({ to });

    emitToUser(app, 'user-42', 'notification', { type: 'test' });

    expect(to).toHaveBeenCalledWith('user:user-42');
    expect(emit).toHaveBeenCalledWith('notification', { type: 'test' });
  });

  test('no-ops when io is not attached (app.get returns undefined)', () => {
    const app = makeApp(undefined);
    expect(() => emitToUser(app, 'user-1', 'event', {})).not.toThrow();
  });

  test('no-ops when io is null', () => {
    const app = makeApp(null);
    expect(() => emitToUser(app, 'user-1', 'event', {})).not.toThrow();
  });

  test('passes payload to emit unchanged', () => {
    const emit = jest.fn();
    const to = jest.fn().mockReturnValue({ emit });
    const app = makeApp({ to });
    const payload = { referralId: 'ref-99', nested: { a: 1 } };

    emitToUser(app, 'user-7', 'referral_result_ready', payload);

    expect(emit).toHaveBeenCalledWith('referral_result_ready', payload);
  });
});
