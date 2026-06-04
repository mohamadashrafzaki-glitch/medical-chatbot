// Centralized error handler - never leaks internals or PHI
const errorHandler = (err, req, res, next) => {
  console.error(`[${req.correlationId || 'no-id'}] Error:`, {
    message: err.message,
    stack: process.env.NODE_ENV === 'development' ? err.stack : undefined,
    path: req.path,
    method: req.method
  });

  // Known error types
  if (err.type === 'entity.parse.failed') {
    return res.status(400).json({ error: 'Invalid JSON in request body' });
  }

  if (err.code === '23505') { // PostgreSQL unique violation
    return res.status(409).json({ error: 'Resource already exists' });
  }

  if (err.code === '23503') { // Foreign key violation
    return res.status(400).json({ error: 'Referenced resource not found' });
  }

  const status = err.statusCode || err.status || 500;
  const message = status >= 500 ? 'Internal server error' : (err.message || 'Request failed');

  res.status(status).json({
    error: message,
    correlationId: req.correlationId
  });
};

module.exports = errorHandler;
