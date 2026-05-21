'use strict';

/**
 * Emit a Socket.IO event to a single user's room.
 * No-op when io is not attached to the app (e.g. test environments that omit it).
 *
 * @param {import('express').Application} app  Express app with io set via app.set('io', io)
 * @param {string} userId                       Target user id
 * @param {string} event                        Socket.IO event name
 * @param {object} payload                      Event payload
 */
function emitToUser(app, userId, event, payload) {
  const io = app.get('io');
  if (io) io.to(`user:${userId}`).emit(event, payload);
}

module.exports = { emitToUser };
