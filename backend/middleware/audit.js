const { query } = require('../config/database');
const logger = require('../utils/logger');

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
        logger.error({ err, action, resourceType, userId: req.user?.id || null, path: req.path }, 'Audit log write failed');
      }
    });
    next();
  };
};

const METHOD_TO_ACTION = {
  POST: 'create',
  PUT: 'update',
  PATCH: 'update',
  DELETE: 'delete',
};

// Global middleware: logs every state-changing request (POST/PUT/PATCH/DELETE).
// Derives resource type and ID from the URL path. req.user may be populated
// later by authenticate middleware — captured at res.on('finish') time.
const autoAudit = (req, res, next) => {
  const action = METHOD_TO_ACTION[req.method];
  if (!action) return next();

  res.on('finish', async () => {
    try {
      const urlPath = (req.originalUrl || req.path || '').split('?')[0];
      const segments = urlPath.replace(/^\/api\//, '').split('/').filter(Boolean);
      // Use first two meaningful (non-UUID, non-numeric) segments for richer context
      const meaningfulSegments = segments.filter(seg =>
        !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(seg) &&
        !/^\d+$/.test(seg)
      );
      const resourceType = meaningfulSegments.slice(0, 2).join('/') || segments[0] || 'unknown';
      // Extract first UUID-like or numeric segment after the resource name
      const resourceId = segments.slice(1).find(seg =>
        /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(seg) ||
        /^\d+$/.test(seg)
      ) || null;

      await query(
        `INSERT INTO audit_logs (user_id, action, resource_type, resource_id, details, ip_address)
         VALUES ($1, $2, $3, $4, $5, $6)`,
        [
          req.user?.id || null,
          action,
          resourceType,
          resourceId,
          JSON.stringify({ method: req.method, path: urlPath, status: res.statusCode }),
          req.ip,
        ]
      );
    } catch (err) {
      logger.error({ err, method: req.method, path: urlPath, userId: req.user?.id || null }, 'Audit log write failed');
    }
  });
  next();
};

module.exports = { auditLog, autoAudit };
