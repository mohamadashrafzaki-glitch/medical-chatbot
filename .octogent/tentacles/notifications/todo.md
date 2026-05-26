# Notifications — Open Items

## Audit
- [x] Audit all `req.app.get('io').emit()` call sites in `backend/routes/` — confirm every emit goes through `backend/utils/realtime.js` helper, none direct; add lint rule or comment
- [x] Document Socket.IO event registry in CONTEXT (payload shape, emitter, consumer for each event) — currently inferred from code

## Resilience
- [x] `socket_service.dart` reconnect strategy — verify exponential backoff implemented; document retry ceiling; add test
- [x] Socket.IO delivery is fire-and-forget — document that the notification DB row is the source of truth and clients should poll on reconnect if events were missed

## Testing
- [x] Add integration test for Socket.IO reconnect in Flutter: simulate disconnect → verify `socket_service.dart` reconnects and re-subscribes (cross-ref mobile-app tentacle)
- [ ] Add Playwright test: pharmacy fulfills order → verify `refill_update` event updates dashboard UI in real time (placeholder spec exists in `web-portals` tentacle; implement it here)
- [ ] Add Jest test: verify `new_notification` is emitted on `PUT /api/appointments/:id/complete-visit` — confirm event fires regardless of referral type (none/followup/lab)
