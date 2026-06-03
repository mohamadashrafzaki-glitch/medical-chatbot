# Mobile App — Open Items

- [x] Wire Socket.IO page-level handlers: `appointment_completed` → post-visit summary notification; `referral_result_ready` → prompt to view lab results page (`app_shell.dart:36-37` — both SnackBar handlers registered in `_connectAndListen`)
- [x] Update CONTEXT.md scope: add `appointments/` and `splash/` page dirs to the 16-domain list; add `page_wiring_smoke_test.dart` to integration tests list (11th test, undocumented)
- [x] [BUG-APP-001] 2FA Error — submitting verification code redirects to blank grey page instead of dashboard. ROOT CAUSE: login_page.dart has uncommitted changes (today) that re-introduced BlocListener+BlocBuilder — commit d759a30 explicitly removed this pattern because LoginPage lingers in GoRouter animation stack during /login→/mfa-verify transition; when Authenticated fires after MFA, lingering BlocBuilder rebuild collides with _RefreshStream redirect → grey page. FIX: revert login_page.dart to committed state: `git checkout HEAD -- medime_app/lib/presentation/pages/auth/login_page.dart` (committed state already has bool _loading+setState loading indicator, direct repo call in _submit, no BlocListener). Then build APK + deploy.
- [x] [BUG-APP-002] Personal Info Edit — tapping edit on profile returns "not available, use portal" error instead of opening edit form
- [x] [BUG-APP-003] Emergency Contacts — adding emergency contacts returns "not available, use portal" error
- [x] [BUG-APP-004] Insurance Info Edit — editing insurance info returns "not available, use portal" error
- [x] [BUG-APP-005] Account Deletion — account not deleted after flow; user can still sign in with same credentials
- [x] [BUG-APP-006] Language Change — language selector only toggles text direction, does not switch language; fewer than 5 options (Arabic missing)
- [x] [BUG-APP-007] Theme Settings — tapping theme in settings shows current state but does not apply dark/light theme change
- [x] [BUG-APP-008] Registration redirect — after email OTP verified, GoRouter redirect (app_router.dart:79) intercepts with `return '/'` before VerifyEmailPage BlocListener can navigate to /register/identity. Fix: change line 79 to `if (loggedIn && onAuthPage && state.matchedLocation != '/mfa-verify' && !state.matchedLocation.startsWith('/register/')) return '/';`. Rebuild APK + deploy.
