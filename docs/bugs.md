# MediMe Bug Tracker

---

## App (Flutter)

<!--
BUG TEMPLATE — copy and fill in:

### [BUG-APP-001] Short title

**Action:** "..."
**Expected:** "..."
**Actual:** "..."
**Stack Trace:**
```
paste terminal output here
```
-->

<!-- ADD APP BUGS BELOW -->

### [BUG-APP-001] 2FA Error <!-- ✅ RESOLVED: edba0a33 single-field OTP + 7c2dd893 2FA status display -->
**Status:** ✅ RESOLVED

**Action:** "Submitting a verification code for 2FA"
**Expected:** "The verification code should be validated and the user should be redirected to the dashboard."
**Actual:** "You get redirected to grey page after submitting the code"

### [BUG-APP-002] Personal Info Edit <!-- ✅ RESOLVED: d2272135 + dac231fd camelCase key mismatch -->
**Status:** ✅ RESOLVED

**Action:** "Clicking edit on personal info page"
**Expected:** "The edit page should open"
**Actual:** "You get an error saying error is not available you can do that through the portal"


### [BUG-APP-003] Emergency contacts <!-- ✅ RESOLVED: ddd96643 emergency contacts save — 5 root causes + 7c2dd893 merge -->
**Status:** ✅ RESOLVED

**Action:** "Adding emergency contacts"
**Expected:** "The emergency contacts should be added to the user's profile"
**Actual:** "You get an error saying error is not available you can do that through the portal"

### [BUG-APP-004] Insurance Info Edit <!-- ✅ RESOLVED: 1a043f8f PUT endpoint + edit UI, 35bbf2b1 tests -->
**Status:** ✅ RESOLVED

**Action:** "Editing insurance info"
**Expected:** "The insurance information should be updated"
**Actual:** "You get an error saying error is not available you can do that through the portal"

### [BUG-APP-005] Account Deletion <!-- ✅ RESOLVED: 88a27111 prevent re-auth, 07a1f377 email obfuscation, 35028ca1 DELETE /users/me -->
**Status:** ✅ RESOLVED

**Action:** "Deleting account"
**Expected:** "The account should be deleted and you should not be able to sign in with the same account and shoud ask you for the password to confirm the deletion and ask if you fully want to delete all your information"
**Actual:** "It takes you to the sign in page and you can still sign in with the same account"

### [BUG-APP-006] Language Change <!-- ✅ RESOLVED: 314ec672 inline EN/AR selector + bottom nav i18n -->
**Status:** ✅ RESOLVED — note: shipped EN/AR (not 5 langs); full locale switch wired

**Action:** "clicking on the language option"
**Expected:** "You get a list of minimum 5 languages to choose from including arabic"
**Actual:** "It takes you to the app settings page which should have a seperate button but inside of it there is language change which only changes the text orientation on the buttons and doesn't change the language"

### [BUG-APP-017] Error banners show raw codes <!-- ✅ RESOLVED: db0a6acd friendly auth errors + 8147a374 ErrorState widget -->
**Status:** ✅ RESOLVED

**Action:** "Submitting wrong credentials at login (and other auth errors)"
**Expected:** "A short plain-language message like 'Invalid credentials'"
**Actual:** "A big banner full of codes (status code, request URI, headers) the user won't understand — raw DioException.toString()"

### [BUG-APP-007] Theme Settings <!-- ✅ RESOLVED: dark theme + ThemeMode.system (AppTheme.darkTheme) -->
**Status:** ✅ RESOLVED

**Action:** "going to settings and clicking on theme"
**Expected:** "it takes you to actual dark theme"
**Actual:** "nothing changes but it say which one it is on and syncs with the phone"
### [BUG-APP-019] Session lost on force-close/restart + same-device approval prompt
**Status:** ✅ RESOLVED — ApiClient refresh mutex + network-error token retention (A), migration 043 (B1), same-device approval skip + 60s rotation grace (B2), stable device_id (B3)

**Action:** "Force-close the app or restart the phone, then reopen the app"
**Expected:** "App remembers the session and goes straight to the homepage without signing in again"
**Actual:** "App asks to sign in again, then also asks to confirm the sign-in from the same device it just signed out of"
**Root cause:** ApiClient refresh interceptor wipes tokens on network errors + no refresh mutex (concurrent 401 race) + backend rotation has no grace window; stale live user_sessions row triggers device-approval gate against the user's own device.
**Root cause #2 (found via emulator repro):** `BlocProvider.create` is lazy — `CheckAuthStatus` was never dispatched at cold start, so the router stayed parked on `/login` (state `AuthInitial`) even with valid tokens in storage. Fixed with `lazy: false` in main.dart. Verified on release APK: login → force-stop → relaunch → homepage, no sign-in.

### [BUG-APP-020] Login-approval push never arrives after reinstall/fresh login
**Status:** ✅ RESOLVED

**Action:** "Sign in on a new device while another device has a live session"
**Expected:** "Existing device receives the Approve/Deny push"
**Actual:** "No push arrives; new device polls forever"
**Root cause:** FCM token registered only in FcmService.initialize (app start) — 401s on a logged-out cold start, and login pages bypass AuthBloc (direct repo call), so users.fcm_token stayed NULL until the next restart-while-logged-in. sendPushToUser silently returns false on NULL token.
**Fix:** AuthBloc._registerFcm() fires in _onCheckAuthStatus before emitting Authenticated — the funnel every auth path (login page, MFA page, cold start) dispatches into. Verified on release APK: fresh install -> login -> PUT /users/fcm-token 200 two seconds later.

---

## Admin Portal

<!--
BUG TEMPLATE — copy and fill in:

### [BUG-ADMIN-001] Short title

**Action:** "..."
**Expected:** "..."
**Actual:** "..."
**Stack Trace:**
```
paste terminal output here
```
-->

<!-- ADD ADMIN BUGS BELOW -->

### [BUG-ADMIN-001] 2FA On badge not visible in users table <!-- ✅ RESOLVED: teal '2FA On' badge driven by mfa_enabled (admin-dashboard.js:91) -->
**Status:** ✅ RESOLVED — distinct teal/slate badge conditional on `u.mfa_enabled`

**Action:** "View Users tab in admin portal"
**Expected:** "Rows where the user has 2FA active show a green '2FA On' badge"
**Actual:** "Every row shows a gray '2FA Off' badge — the green badge is drowned out and imperceptible"

### [BUG-ADMIN-002] Disable 2FA / all admin actions return 429 Too Many Requests <!-- ✅ RESOLVED: 467b79b9 + c6b0c020 explicit per-IP keyGenerator on all limiters -->
**Status:** ✅ RESOLVED — per-IP keyGenerator fixes nginx req.ip=127.0.0.1 bucket collapse

**Action:** "Click 'Stop 2FA' on a user in admin portal (or perform multiple admin API calls)"
**Expected:** "2FA is disabled for the selected user"
**Actual:** "Returns 429 Too Many Requests — root cause: nginx proxy makes all requests appear as req.ip=127.0.0.1, collapsing all users into one 200-req/15min rate-limit bucket"

---

## Provider Portal

<!--
BUG TEMPLATE — copy and fill in:

### [BUG-PROVIDER-001] Short title

**Action:** "..."
**Expected:** "..."
**Actual:** "..."
**Stack Trace:**
```
paste terminal output here
```
-->

<!-- ADD PROVIDER BUGS BELOW -->
