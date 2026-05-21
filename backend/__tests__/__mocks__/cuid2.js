// Stub for @paralleldrive/cuid2 — only needed inside formidable,
// which is not exercised by our JSON-only API tests.
module.exports = {
  createId: () => 'test-cuid',
  init: () => () => 'test-cuid',
};
