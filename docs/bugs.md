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

### [BUG-APP-001] 2FA Error <!-- dispatched -->

**Action:** "Submitting a verification code for 2FA"
**Expected:** "The verification code should be validated and the user should be redirected to the dashboard."
**Actual:** "You get redirected to grey page after submitting the code"

### [BUG-APP-002] Personal Info Edit <!-- dispatched -->

**Action:** "Clicking edit on personal info page"
**Expected:** "The edit page should open"
**Actual:** "You get an error saying error is not available you can do that through the portal"


### [BUG-APP-003] Emergency contacts <!-- dispatched -->

**Action:** "Adding emergency contacts"
**Expected:** "The emergency contacts should be added to the user's profile"
**Actual:** "You get an error saying error is not available you can do that through the portal"

### [BUG-APP-004] Insurance Info Edit <!-- dispatched -->

**Action:** "Editing insurance info"
**Expected:** "The insurance information should be updated"
**Actual:** "You get an error saying error is not available you can do that through the portal"

### [BUG-APP-005] Account Deletion <!-- dispatched -->

**Action:** "Deleting account"
**Expected:** "The account should be deleted and you should not be able to sign in with the same account and shoud ask you for the password to confirm the deletion and ask if you fully want to delete all your information"
**Actual:** "It takes you to the sign in page and you can still sign in with the same account"

### [BUG-APP-006] Language Change <!-- dispatched -->

**Action:** "clicking on the language option"
**Expected:** "You get a list of minimum 5 languages to choose from including arabic"
**Actual:** "It takes you to the app settings page which should have a seperate button but inside of it there is language change which only changes the text orientation on the buttons and doesn't change the language"

### [BUG-APP-017] Error banners show raw codes <!-- dispatched -->

**Action:** "Submitting wrong credentials at login (and other auth errors)"
**Expected:** "A short plain-language message like 'Invalid credentials'"
**Actual:** "A big banner full of codes (status code, request URI, headers) the user won't understand — raw DioException.toString()"

### [BUG-APP-007] Theme Settings <!-- dispatched -->

**Action:** "going to settings and clicking on theme"
**Expected:** "it takes you to actual dark theme"
**Actual:** "nothing changes but it say which one it is on and syncs with the phone"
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

### [BUG-ADMIN-001] 2FA On badge not visible in users table <!-- dispatched -->

**Action:** "View Users tab in admin portal"
**Expected:** "Rows where the user has 2FA active show a green '2FA On' badge"
**Actual:** "Every row shows a gray '2FA Off' badge — the green badge is drowned out and imperceptible"

### [BUG-ADMIN-002] Disable 2FA / all admin actions return 429 Too Many Requests <!-- dispatched -->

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
