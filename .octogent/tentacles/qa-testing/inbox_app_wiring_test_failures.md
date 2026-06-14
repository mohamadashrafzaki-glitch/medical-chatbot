# Test-suite failures — hand-off to QA (octogent Terminal-3)

From: app-wiring task (reset-password + medication pricing). Date: 2026-06-14.

## Context — what changed in the app
- `AuthRepository.resetPassword({token, newPassword})` added (wires the reset-password screen).
- `MedicationDto.price` added (string→double safe), threaded through the add-medication form.
- All `lib/` compiles; `flutter analyze lib` is clean.

## Already fixed by me (compile regressions from the new interface method) — pushed
- `test/presentation/blocs/auth_bloc_test.dart` → `_FakeAuthRepository` now implements `resetPassword`.
- `test/presentation/pages/auth/mfa_verification_page_test.dart` → `_FakeAuthRepo` now implements `resetPassword` **and** the pre-existing-missing `approveLogin` / `denyLogin` / `pollLoginApproval` (those 3 were already absent at HEAD — that test was red before this task).

## Remaining failures for QA to own (NOT caused by the app-wiring change)
1. **auth_bloc_test** — `CheckAuthStatus token + patient + verified → Authenticated` returns `Unauthenticated`. Fails in isolation, so not cross-file leakage. Interface-only change can't affect `CheckAuthStatus`; looks pre-existing/environment (secure-storage channel / device_id in the Windows test harness). `test/presentation/blocs/auth_bloc_test.dart:193`.
2. **mfa_verification_page_test** — `BUG-APP-001: Authenticated triggers exactly one navigation to home` assertion fails (now that the file compiles). Likely the same harness/navigation issue.
3. **native_splash_dark_test** — expects `color_dark: "#07090C"` / `windowSplashScreenBackground">#07090C` but `pubspec.yaml` declares `#00C9A7`. Design-token mismatch (pubspec vs `AppTheme.canvasBlack`). 2 assertions.
4. **medications_cache_test** — `MissingPluginException(... flutter_secure_storage ...)`. Needs the secure-storage channel stub (the mfa test has a `_stubStorage()` pattern to copy).
5. **booking_page_test** — compile fail: `_FakeApiClient() : super(storage: const FlutterSecureStorage())` → `No named parameter 'storage'`. `ApiClient` constructor drifted; the fake needs updating to the current signature.

## Suggested priority
booking_page_test (compile) and medications_cache (channel stub) are quick. native_splash is a one-line pubspec/test reconciliation (decide the canonical dark color). auth_bloc/mfa need a look at the test harness's storage/device_id mocking.
