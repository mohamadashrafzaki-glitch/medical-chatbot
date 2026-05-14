// Standalone seed runner — call once before suites that need the accounts.
const { ensureTestAccounts } = require('./fixtures/seed.ts');

(async () => {
  try {
    await ensureTestAccounts();
    console.log('Test accounts seeded OK');
  } catch (e) {
    console.error('Seed failed:', e.message);
    process.exit(1);
  }
})();
