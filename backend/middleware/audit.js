const { query } = require('../config/database');

// Log all access to sensitive resources for HIPAA-style audit trail
const auditLog = (action, resourceType) => {
  return async (req, res, next) => {
    // Log after response
    res.on('finish', async () => {
      try {
        await query(
          `INSERT INTO audit_logs (user_id, action, resource_type, resource_id, details, ip_address)
           VALUES ($1, $2, $3, $4, $5, $6)`,
          [
            req.user?.id || null,
            action,
            resourceType,
            req.params.id || null,
            JSON.stringify({ method: req.method, path: req.path, status: res.statusCode }),
            req.ip
          ]
        );
      } catch (err) {
        console.error('Audit log error:', err.message);
      }
    });
    next();
  };
};

module.exports = { auditLog };
