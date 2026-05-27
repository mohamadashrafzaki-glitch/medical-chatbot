# Form Controller Audit — mobile-app-swarm-8

Date: 2026-05-27  
Branch: octogent/mobile-app-swarm-8

## Controllers Found & Status

### Auth Pages

| File | Controller(s) | initState | dispose | Status |
|------|--------------|-----------|---------|--------|
| `login_page.dart` | `_emailController`, `_passwordController` | final field init | ✅ present (added) | FIXED |
| `register_page.dart` | `_emailC`, `_passC`, `_firstC`, `_lastC`, `_chronicC`, `_operationsC`, `_transplantsC` | ✅ `initState` | ✅ `dispose()` disposes all 7 | OK |
| `forgot_password_page.dart` | `_emailC` | final field init | ✅ present | OK |
| `reset_password_page.dart` | `_passwordCtrl`, `_confirmCtrl` | final field init | ✅ present | OK |
| `email_verification_page.dart` | `_controllers` (list of 6) | ✅ generated in `initState` | ✅ loop disposes all | OK |
| `mfa_verification_page.dart` | `_codeController` | final field init | ✅ present | OK |

### Profile Pages

| File | Controller(s) | initState | dispose | Status |
|------|--------------|-----------|---------|--------|
| `profile_page.dart` | `_firstC`, `_lastC`, `_phoneC`, `_cityC`, `_countryC`, `_chronicC`, `_operationsC`, `_transplantsC`, `_currentPwC`, `_newPwC`, `_confirmPwC`, `_emailC` (12 total) | ✅ all created in `initState` | ✅ loop disposes all 12 | OK |
| `profile_page.dart` (dialog) | `otpC` (email-change OTP dialog) | local to `_showEmailOtpDialog` | ✅ disposed in Cancel path and success path | OK |
| `security_settings_page.dart` | `_totpController` | final field init | ✅ present | OK |

### Feature Pages

| File | Controller(s) | initState | dispose | Status |
|------|--------------|-----------|---------|--------|
| `chatbot_page.dart` | `_controller`, `_scrollController` | ✅ `initState` | ✅ both disposed | OK |
| `booking/doctor_detail_page.dart` | `_notesController` | ✅ `initState` | ✅ present | OK |
| `family_page.dart` | `contactC` (invite dialog, local) | local to `_showInviteDialog` | ✅ disposed after `await showDialog` (FIXED: converted to async) | FIXED |
| `medication_page.dart` | `nameC`, `customDosageC`, `totalC` (add dialog, local) | local to `_showAddMedDialog` | ✅ disposed after `await showDialog` (FIXED) | FIXED |
| `medication_page.dart` | `dosesC` (update doses dialog, local) | local to `_showUpdateDosesDialog` | ✅ disposed after `await showDialog` (FIXED) | FIXED |

## International Phone Field (`IntlPhoneField`)

- Package: `intl_phone_field: ^3.2.0` (from `pubspec.yaml`)
- Used in: `register_page.dart` → `_buildStep2()`
- **Controller interface**: No explicit `TextEditingController` — `onChanged` callback captures `phone.completeNumber` into `_fullPhone` string. This is the correct pattern for `intl_phone_field` v3.
- **Visual container**: Used directly without `FieldBox` wrapping — inherits global `InputDecorationTheme` (border-radius 10px, surface fill). No fixed-height wrapper applied, so the flag dropdown selector is not clipped.
- **Validation**: `validator: (v) => null` with `autovalidateMode: AutovalidateMode.disabled` — phone is optional per the backend schema (uses `if (_fullPhone.isNotEmpty)`). No regression.
- **`onChanged` callback**: Connected to `_fullPhone` state variable, submitted in `_submit()`. WORKING.

## Visual Style Compliance (UI Proposal Screen 02)

| Spec | Login page | Status |
|------|-----------|--------|
| `field-box`: `border: 1.5px solid #E2E8F0` | `_kBorder` = `#E2E8F0`, width 1.5 in `_fieldDecoration` | ✅ |
| `border-radius: 12px` | `BorderRadius.circular(12)` | ✅ |
| `height: 56px` | `SizedBox(height: 56, ...)` in `_FieldWrap` | ✅ |
| `background: #FFFFFF` | `fillColor: _kSurface` = `#FFFFFF` | ✅ |
| Gradient button 56px height | `SizedBox(height: 56)` wrapping gradient `DecoratedBox` | ✅ |

## Fixes Applied

1. **`login_page.dart`**: Added `dispose()` method to properly free `_emailController` and `_passwordController`. (Another swarm worker completed the visual overhaul; disposal was already included in that update.)
2. **`family_page.dart`**: Converted `_showInviteDialog` from `void` to `Future<void>`, added `await` to `showDialog`, disposed `contactC` after dialog closes.
3. **`medication_page.dart`**: Added `nameC.dispose()`, `customDosageC.dispose()`, `totalC.dispose()` after `_showAddMedDialog`'s dialog closes. Added `dosesC.dispose()` after `_showUpdateDosesDialog`'s dialog closes.

## Validation Display

All form validation in this codebase uses:
- Manual `setState(() => _errorMessage = ...)` pattern (not `Form` + `FormField` validators) for auth pages
- `DropdownButtonFormField` validators are either null or absent — inline error display via `_ErrorBanner` widget
- No `GlobalKey<FormState>` in use — validation is imperative, not declarative

This approach is consistent across the codebase. No Form widget hierarchy issues found that would break validation display.
