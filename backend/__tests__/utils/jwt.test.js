const jwt = require('jsonwebtoken');
const { generateRefreshToken } = require('../../utils/jwt');

const DAY_SECONDS = 24 * 60 * 60;
const TOLERANCE_SECONDS = 5;

describe('generateRefreshToken TTL', () => {
  afterEach(() => {
    delete process.env.REFRESH_TOKEN_TTL;
  });

  it('defaults the refresh token lifetime to 90 days', () => {
    const token = generateRefreshToken('user-123');
    const { iat, exp } = jwt.decode(token);

    expect(exp - iat).toBeCloseTo(90 * DAY_SECONDS, -1);
    expect(Math.abs(exp - iat - 90 * DAY_SECONDS)).toBeLessThanOrEqual(TOLERANCE_SECONDS);
  });

  it('honors the REFRESH_TOKEN_TTL env override', () => {
    process.env.REFRESH_TOKEN_TTL = '30d';
    const token = generateRefreshToken('user-123');
    const { iat, exp } = jwt.decode(token);

    expect(Math.abs(exp - iat - 30 * DAY_SECONDS)).toBeLessThanOrEqual(TOLERANCE_SECONDS);
  });
});
