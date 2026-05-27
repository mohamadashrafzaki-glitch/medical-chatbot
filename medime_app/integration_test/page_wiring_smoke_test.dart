// Page-wiring smoke test — navigates to every route in AppRouter and asserts
// a Scaffold renders without crash. Covers the 15 routes not exercised by any
// other integration test file.
//
// Run:
//   flutter test integration_test/page_wiring_smoke_test.dart \
//     -d emulator-5554 --dart-define=SKIP_FCM=true
//
// Uses the single-testWidgets pattern (same as app_test.dart) to avoid
// Firebase/GetIt/secure-storage state bleed between test blocks.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:integration_test/integration_test.dart';
import 'package:medime_app/main.dart' as app;
import 'package:medime_app/core/router/app_router.dart';
import 'package:medime_app/presentation/pages/booking/booking_result_page.dart';

const String _email = String.fromEnvironment('TEST_EMAIL',
    defaultValue: 'carol.white@medime-test.com');
const String _pass = String.fromEnvironment('TEST_PASS',
    defaultValue: 'password123');

Future<void> _pump(WidgetTester tester, {int seconds = 2}) async {
  for (var i = 0; i < seconds * 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('All routes render a Scaffold without crash', (tester) async {
    final failures = <String>[];

    void check(String route) {
      if (find.byType(Scaffold).evaluate().isNotEmpty) {
        print('  PASS  $route');
      } else {
        failures.add(route);
        print('  FAIL  $route — Scaffold not found');
      }
    }

    // ── Boot unauthenticated ─────────────────────────────────────────────────
    try { await const FlutterSecureStorage().deleteAll(); } catch (_) {}
    app.main();
    await _pump(tester, seconds: 8);

    final unauthenticated = find.byType(TextField).evaluate().length >= 2 &&
        find.byIcon(Icons.home_rounded).evaluate().isEmpty;
    print('  INFO  unauthenticated=$unauthenticated');

    // ── Public (auth) pages ──────────────────────────────────────────────────
    // These routes are allowlisted in the GoRouter redirect — no login needed.
    if (unauthenticated) {
      AppRouter.router.go('/register');
      await _pump(tester, seconds: 2);
      check('/register');

      AppRouter.router.go('/forgot-password');
      await _pump(tester, seconds: 2);
      check('/forgot-password');

      // token query param read at route build time; empty string is valid
      AppRouter.router.go('/reset-password?token=smoke-test');
      await _pump(tester, seconds: 2);
      check('/reset-password');

      // /verify-email builder casts state.extra as String — must pass email
      AppRouter.router.go('/verify-email', extra: 'smoke@test.com');
      await _pump(tester, seconds: 2);
      check('/verify-email');

      // /mfa-verify builder casts state.extra as Map<String, String>
      AppRouter.router.go('/mfa-verify',
          extra: {'mfaToken': 'smoke-token', 'mfaPreference': 'totp'});
      await _pump(tester, seconds: 2);
      check('/mfa-verify');
    } else {
      print('  SKIP  auth pages — app auto-logged in from cache');
    }

    // ── Login ────────────────────────────────────────────────────────────────
    AppRouter.router.go('/login');
    await _pump(tester, seconds: 3);

    final loginFields = find.byType(TextField);
    if (loginFields.evaluate().length >= 2) {
      await tester.enterText(loginFields.first, _email);
      await tester.enterText(loginFields.at(1), _pass);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In').first);
      await _pump(tester, seconds: 12);
    }

    final onHome = find.byIcon(Icons.home_rounded).evaluate().isNotEmpty;
    if (!onHome) {
      failures.add('LOGIN_FAILED');
      print('  FAIL  Login — home shell not reached');
      expect(failures, isEmpty,
          reason: 'Login failed; cannot test authenticated pages');
      return;
    }
    print('  PASS  Login');

    // ── Authenticated shell pages ─────────────────────────────────────────────

    AppRouter.router.go('/appointments');
    await _pump(tester, seconds: 3);
    check('/appointments');

    AppRouter.router.go('/reports');
    await _pump(tester, seconds: 3);
    check('/reports');

    // /report/:id — API will 404 for a fake id; page must still render
    AppRouter.router.go('/report/smoke-report-id');
    await _pump(tester, seconds: 3);
    check('/report/:id');

    AppRouter.router.go('/summary');
    await _pump(tester, seconds: 3);
    check('/summary');

    AppRouter.router.go('/notifications');
    await _pump(tester, seconds: 3);
    check('/notifications');

    AppRouter.router.go('/pharmacy-order');
    await _pump(tester, seconds: 3);
    check('/pharmacy-order');

    AppRouter.router.go('/settings');
    await _pump(tester, seconds: 3);
    check('/settings');

    AppRouter.router.go('/security-settings');
    await _pump(tester, seconds: 3);
    check('/security-settings');

    // /family-member — isSelf:false skips API call so no network required
    AppRouter.router.go('/family-member', extra: {
      'isSelf': false,
      'data': {
        'id': 'smoke-member-id',
        'full_name': 'Smoke Member',
        'relationship': 'Spouse',
        'date_of_birth': '1990-01-01',
        'gender': 'male',
      },
    });
    await _pump(tester, seconds: 2);
    check('/family-member');

    // /medication-refill/:id — all display data comes from extra (no API call
    // until the user taps submit)
    AppRouter.router.go('/medication-refill/smoke-med-id', extra: {
      'medicationName': 'Aspirin',
      'dosage': '100mg',
      'daysRemaining': 5,
    });
    await _pump(tester, seconds: 2);
    check('/medication-refill/:id');

    // /booking-result — pure display page; data fully from extra
    AppRouter.router.go('/booking-result', extra: {
      'result': BookingResultType.success,
      'confirmationId': 'SMOKE-001',
      'doctorName': 'Dr. Smoke',
      'date': '2026-06-01',
      'time': '09:00',
      'errorMessage': null,
    });
    await _pump(tester, seconds: 2);
    check('/booking-result');

    // ── Summary ──────────────────────────────────────────────────────────────
    print('\n─────────────────────────────────────────────────────────────');
    if (failures.isEmpty) {
      print('  ALL ROUTES PASS');
    } else {
      print('  FAILED ROUTES: ${failures.join(", ")}');
    }
    print('─────────────────────────────────────────────────────────────\n');

    expect(failures, isEmpty,
        reason: 'Routes failed to render: ${failures.join(", ")}');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
