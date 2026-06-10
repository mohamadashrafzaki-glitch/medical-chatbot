# Notifications & Real-time

Socket.IO event bus + push notification inbox for all roles.

## Scope

### Backend
- `backend/routes/notifications.routes.js` â€” push notification inbox: `GET /api/notifications`, `GET /api/notifications/unread-count`, `PUT /api/notifications/:id/read`, `PUT /api/notifications/mark-all-read`, `DELETE /api/notifications/:id`. All routes use `any_auth`; `WHERE user_id = $1` prevents cross-user access.
- `backend/utils/realtime.js` â€” Socket.IO bridge; `req.app.get('io')` wrapper. All route files MUST emit via this helper, never direct. Emits are fire-and-forget; failures are silent (Socket.IO best-effort delivery).
- `backend/__tests__/notifications.test.js` â€” Jest unit tests for notification inbox routes
- `backend/__tests__/realtime.test.js` â€” Jest unit tests for realtime.js helper

### Mobile
- `medime_app/lib/core/network/socket_service.dart` â€” Socket.IO client; handles connect/disconnect/reconnect lifecycle; exposes event streams consumed by BLoCs and pages

### Socket.IO Event Registry

All events are emitted via `emitToUser(app, userId, event, payload)` in `backend/utils/realtime.js`.
Room pattern: `user:<userId>`. Delivery is fire-and-forget; no ACK, no retry.

#### `notification`

Generic real-time hint that a DB notification row was written. Consumers should re-fetch
`GET /api/notifications` for the full record; the payload alone is not authoritative.

| Field | Type | Notes |
|---|---|---|
| `type` | `string` | `'appointment'` or `'order'` |
| `message` | `string` | Human-readable summary â€” present when emitted by `appointments.routes.js` or `pharmacy.routes.js` |
| `orderNumber` | `string` | Present instead of `message` when emitted by `refills.routes.js` |

**Emitters:**

| Route file | Trigger endpoint | Target user | Payload variant |
|---|---|---|---|
| `appointments.routes.js` | `POST /api/appointments/book` | booking patient | `{ type: 'appointment', message: 'Appointment confirmed' }` |
| `pharmacy.routes.js` | `POST /api/pharmacy/order` | ordering patient | `{ type: 'order', message: 'Order <num> placed' }` |
| `refills.routes.js` | `POST /api/refills/submit` | pharmacy user | `{ type: 'order', orderNumber: '<num>' }` |

**Consumers:** Flutter `SocketService.on('notification', handler)` â€” generic listener; no active
page-level handlers currently registered. Web dashboards do not subscribe to this event.

---

#### `refill_update`

Status change on a refill order; emitted to the patient who placed the order.

| Field | Type | Notes |
|---|---|---|
| `orderId` | `string` | UUID of the refill order |
| `orderNumber` | `string` | Human-readable order number (e.g. `ORD-00042`) |
| `status` | `string` | New status value (e.g. `'processing'`, `'ready'`, `'fulfilled'`) |

**Emitters:**

| Route file | Trigger endpoint | Notes |
|---|---|---|
| `refills.routes.js` | `PUT /api/refills/orders/:id/status` | pharmacy or admin role |
| `pharmacy.routes.js` | `PUT /api/pharmacy/orders/:id/status` | pharmacy-scoped status update |
| `pharmacy.routes.js` | `PUT /api/pharmacy/orders/:id/fulfill` | pharmacy fulfill action |

**Consumers:** Flutter `SocketService.on('refill_update', handler)` â€” no active page-level
handlers currently registered. Web dashboards do not subscribe to this event.

---

#### `appointment_completed`

Fired when a doctor submits the post-visit dispatcher. Signals the patient that visit notes,
referrals, and/or follow-up reminders have been written.

| Field | Type | Notes |
|---|---|---|
| `appointmentId` | `string` | UUID of the completed appointment |
| `nextAction` | `string` | One of `'none'`, `'followup'`, `'lab'` â€” matches dispatcher payload |

**Emitters:**

| Route file | Trigger endpoint | Target user |
|---|---|---|
| `appointments.routes.js` | `PUT /api/appointments/:id/complete-visit` | appointment patient |

**Consumers:** Flutter `SocketService.on('appointment_completed', handler)` â€” no active
page-level handlers currently registered. FCM push also sent alongside Socket.IO.

---

#### `referral_result_ready`

Lab has uploaded results for a referral. Patient receives both Socket.IO and FCM notification.

| Field | Type | Notes |
|---|---|---|
| `referralId` | `string` | UUID of the referral record |

**Emitters:**

| Route file | Trigger endpoint | Target user |
|---|---|---|
| `appointments.routes.js` | `PUT /api/appointments/referrals/:id/upload` | referral patient |

**Consumers:** Flutter `SocketService.on('referral_result_ready', handler)` â€” no active
page-level handlers currently registered. FCM push also sent alongside Socket.IO.

---

## Key Decisions
- **Web consumers are poll-based**: `website/js/` has no Socket.IO client code. The event bus is mobile-only on the consumer side.
- **`refill_update` dual-emit**: emitted by both `refills.routes.js` and `pharmacy.routes.js` â€” any test covering this event must account for both emitters.
- **Dual-channel delivery**: `appointment_completed` and `referral_result_ready` fire both FCM push and Socket.IO together â€” ensures delivery when the client is offline.
- **realtime.js is the only emit path**: direct `req.app.get('io')` calls in route files are a convention violation. Routes added after `realtime.js` was introduced (`realtime.test.js` commit) must use the helper.
- **`app.set('io', io)` bridge**: Socket.IO instance stored in Express app state so route files don't import it directly. Pattern set in `server.js`; consistent across all 20 routes.
- **No Socket.IO auth middleware**: Socket connections are not JWT-gated at the socket layer. Notification delivery is fire-and-forget; the DB row is the source of truth; the route enforces `WHERE user_id = $1` ownership.
- **Flutter reconnect**: `socket_service.dart` implements exponential back-off via `reconnectWithBackoff()`. Base delay 1 s, doubles each attempt, ceiling 30 s, max 6 retries. `_retryAttempt` resets to 0 on successful connect. See `socket_service.dart:27-107`.

## Conventions
- Notification DB rows live in `notifications` table (schema.sql). Route reads from DB; Socket.IO is a real-time hint, not the authoritative store.
- FCM token updated by `PUT /api/users/fcm-token` (owned by backend-api tentacle, not this one).
- `backend/utils/fcm.js` owned by **backend-api** tentacle â€” only the Socket.IO event bus is owned here.

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:backend-patterns`
- `ecc:security-review`
- `ecc:flutter-dart-code-review`
- `ecc:unified-notifications-ops`
- `testing-flutter-on-emulator`
<!-- octogent:suggested-skills:end -->
