'use strict';

const fs = require('fs');
const path = require('path');
const { emitToUser } = require('../../utils/realtime');

const ROUTES_DIR = path.resolve(__dirname, '../../routes');

function readRouteFiles() {
  return fs.readdirSync(ROUTES_DIR)
    .filter(f => f.endsWith('.routes.js'))
    .map(f => ({
      name: f,
      content: fs.readFileSync(path.join(ROUTES_DIR, f), 'utf8'),
    }));
}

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

describe('realtime.js call-site audit — routes must use emitToUser helper', () => {
  const routeFiles = readRouteFiles();

  test('no route file calls req.app.get("io") directly', () => {
    const directUsages = routeFiles.filter(f =>
      /req\.app\.get\(['"]io['"]\)/.test(f.content)
    );
    if (directUsages.length > 0) {
      const names = directUsages.map(f => f.name).join(', ');
      throw new Error(`Direct req.app.get('io') found in: ${names} — use emitToUser() from utils/realtime.js`);
    }
  });

  test('routes that emit Socket.IO events import emitToUser from utils/realtime', () => {
    const emitters = routeFiles.filter(f =>
      /emitToUser/.test(f.content)
    );
    const missingImport = emitters.filter(f =>
      !/require\(['"].*utils\/realtime['"]\)/.test(f.content)
    );
    if (missingImport.length > 0) {
      const names = missingImport.map(f => f.name).join(', ');
      throw new Error(`emitToUser used without importing from utils/realtime in: ${names}`);
    }
  });

  test('known emitting routes use the helper for all Socket.IO calls', () => {
    const emittingRoutes = ['appointments.routes.js', 'refills.routes.js', 'pharmacy.routes.js'];
    for (const name of emittingRoutes) {
      const file = routeFiles.find(f => f.name === name);
      expect(file).toBeDefined();
      expect(/emitToUser/.test(file.content)).toBe(true);
      expect(/req\.app\.get\(['"]io['"]\)/.test(file.content)).toBe(false);
    }
  });
});
