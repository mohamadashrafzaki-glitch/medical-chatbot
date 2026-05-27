# Mobile App — Open Items

- [x] Wire Socket.IO page-level handlers: `appointment_completed` → post-visit summary notification; `referral_result_ready` → prompt to view lab results page (`app_shell.dart:36-37` — both SnackBar handlers registered in `_connectAndListen`)
- [ ] Update CONTEXT.md scope: add `appointments/` and `splash/` page dirs to the 16-domain list; add `page_wiring_smoke_test.dart` to integration tests list (11th test, undocumented)
