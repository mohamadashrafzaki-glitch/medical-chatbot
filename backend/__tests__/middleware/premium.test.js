jest.mock('../../config/database', () => ({ pool: { query: jest.fn() } }));

const { requirePremium } = require('../../middleware/premium');
const { pool: mockPool } = require('../../config/database');

function makeReq(userId) { return { user: { id: userId } }; }
function makeRes() {
  const res = {};
  res.status = jest.fn().mockReturnValue(res);
  res.json = jest.fn().mockReturnValue(res);
  return res;
}

test('calls next() for premium user', async () => {
  mockPool.query.mockResolvedValueOnce({ rows: [{ tier: 'premium' }] });
  const next = jest.fn();
  await requirePremium(makeReq('user-1'), makeRes(), next);
  expect(next).toHaveBeenCalled();
});

test('returns 403 for basic tier', async () => {
  mockPool.query.mockResolvedValueOnce({ rows: [{ tier: 'basic' }] });
  const res = makeRes();
  await requirePremium(makeReq('user-1'), res, jest.fn());
  expect(res.status).toHaveBeenCalledWith(403);
  expect(res.json).toHaveBeenCalledWith(
    expect.objectContaining({ code: 'PREMIUM_REQUIRED' })
  );
});

test('returns 403 when no subscription row', async () => {
  mockPool.query.mockResolvedValueOnce({ rows: [] });
  const res = makeRes();
  await requirePremium(makeReq('user-1'), res, jest.fn());
  expect(res.status).toHaveBeenCalledWith(403);
});

test('calls next(err) on DB error', async () => {
  const dbErr = new Error('DB down');
  mockPool.query.mockRejectedValueOnce(dbErr);
  const next = jest.fn();
  await requirePremium(makeReq('user-1'), makeRes(), next);
  expect(next).toHaveBeenCalledWith(dbErr);
});
