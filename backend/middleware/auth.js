const jwt = require('jsonwebtoken');
const { query } = require('../config/database');

if (!process.env.JWT_SECRET) {
  throw new Error('JWT_SECRET env var required');
}

// Verify JWT token and attach user to request
const authenticate = async (req, res, next) => {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return res.status(401).json({ error: 'Access token required' });
    }

    const token = authHeader.split(' ')[1];
    const decoded = jwt.verify(token, process.env.JWT_SECRET);

    if (!decoded.userId || typeof decoded.userId !== 'string') {
      return res.status(401).json({ error: 'Invalid token' });
    }

    const result = await query(
      'SELECT u.id, u.email, u.role, u.is_active, u.preferred_language, u.is_super_admin FROM users u WHERE u.id = $1',
      [decoded.userId]
    );

    if (result.rows.length === 0 || !result.rows[0].is_active) {
      return res.status(401).json({ error: 'User not found or inactive' });
    }

    req.user = result.rows[0];
    next();
  } catch (err) {
    if (err.name === 'TokenExpiredError') {
      return res.status(401).json({ error: 'Token expired', code: 'TOKEN_EXPIRED' });
    }
    return res.status(401).json({ error: 'Invalid token' });
  }
};

// Role-based access control middleware factory
const authorize = (...allowedRoles) => {
  return (req, res, next) => {
    if (!req.user) {
      return res.status(401).json({ error: 'Authentication required' });
    }
    if (!allowedRoles.includes(req.user.role)) {
      return res.status(403).json({ error: 'Insufficient permissions' });
    }
    next();
  };
};

// Convenience: combine authenticate + authorize in one call
const requireAuth = (...roles) => [authenticate, authorize(...roles)];

module.exports = { authenticate, authorize, requireAuth };
