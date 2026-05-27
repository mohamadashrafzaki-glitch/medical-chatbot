# Mobile App — Open Items

- [x] Wire Socket.IO page-level handlers: `appointment_completed` → post-visit summary notification; `referral_result_ready` → prompt to view lab results page (`app_shell.dart:36-37` — both SnackBar handlers registered in `_connectAndListen`)
- [x] Update CONTEXT.md scope: add `appointments/` and `splash/` page dirs to the 16-domain list; add `page_wiring_smoke_test.dart` to integration tests list (11th test, undocumented)
- [x] [BUG-APP-001] 2FA Error — submitting verification code redirects to blank grey page instead of dashboard
- [x] [BUG-APP-002] Personal Info Edit — tapping edit on profile returns "not available, use portal" error instead of opening edit form
- [x] [BUG-APP-003] Emergency Contacts — adding emergency contacts returns "not available, use portal" error
- [x] [BUG-APP-004] Insurance Info Edit — editing insurance info returns "not available, use portal" error
- [x] [BUG-APP-005] Account Deletion — account not deleted after flow; user can still sign in with same credentials
- [x] [BUG-APP-006] Language Change — language selector only toggles text direction, does not switch language; fewer than 5 options (Arabic missing)
- [x] [BUG-APP-007] Theme Settings — tapping theme in settings shows current state but does not apply dark/light theme change
