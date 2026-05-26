const Redis = require('ioredis');

let _client = null;

/**
 * Returns a shared Redis client, or null if REDIS_URL is not set.
 * Uses lazyConnect + enableOfflineQueue:false so a missing/down Redis
 * never blocks the process — callers must handle null and catch errors.
 */
function getRedisClient() {
  if (!process.env.REDIS_URL) return null;
  if (!_client) {
    _client = new Redis(process.env.REDIS_URL, {
      lazyConnect: true,
      enableOfflineQueue: false,
      maxRetriesPerRequest: 1,
    });
    _client.on('error', (err) => {
      if (process.env.NODE_ENV !== 'test') {
        console.error('[Redis] connection error:', err.message);
      }
    });
  }
  return _client;
}

module.exports = { getRedisClient };
