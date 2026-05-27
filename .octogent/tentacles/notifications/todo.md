# Notifications — Open Items

- [x] Add Jest test: verify `notification` event is emitted on `PUT /api/appointments/:id/complete-visit` — confirm event fires regardless of referral type (none/followup/lab)
- [x] Add Jest coverage for `appointment_completed` event: verify FCM + Socket.IO both fire on `PUT /api/appointments/:id/complete-visit` (distinct from generic `notification` event above)
