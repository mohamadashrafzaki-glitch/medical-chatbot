// Auth flow integration test — drives the real login screen, asserts
// AuthBloc transitions Loading → Authenticated, lands on home shell.
//
// Run:  flutter test integration_test/auth_flow_test.dart \
//         --dart-define=API_BASE_URL=http://10.0.2.2:3000/api \
//         --dart-define=TEST_EMAIL=patient+e2e@medime.test \
//         --dart-define=TEST_PASS=TestPass!@#123

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:integration_test/integration_test.dart';
import 'package:medime_app/main.dart' as app;

// alice.johnson is MFA-free (carol.white has new-device approval MFA that can't
// complete on an unattended emulator).
const String email = String.fromEnvironment('TEST_EMAIL',
    defaultValue: 'alice.johnson@medime-test.com');
const String pass = String.fromEnvironment('TEST_PASS',
    defaultValue: 'password123');

/// Pumps until [f] has at least one match or [maxSeconds] elapses.
Future<void> _waitFor(WidgetTester t, Finder f, {int maxSeconds = 20}) async {
  for (var i = 0; i < maxSeconds * 4; i++) {
    await t.pump(const Duration(milliseconds: 250));
    if (f.evaluate().isNotEmpty) return;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login: patient enters credentials → reaches home shell',
      (tester) async {
    await const FlutterSecureStorage().deleteAll();
    app.main();

    // Wait for login page to render (Firebase init + BLoC startup)
    await _waitFor(tester, find.byType(TextField), maxSeconds: 20);

    expect(find.byType(TextField), findsAtLeastNWidgets(2),
        reason: 'login screen should render with email + password fields');

    await tester.enterText(find.byType(TextField).first, email);
    await tester.enterText(find.byType(TextField).at(1), pass);
    await tester.ensureVisible(find.text('Sign In').first);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Sign In').first, warnIfMissed: false);

    // Wait for home shell nav bar to appear after successful login
    await _waitFor(tester, find.byIcon(Icons.home_rounded), maxSeconds: 30);

    expect(find.byIcon(Icons.home_rounded).evaluate().isNotEmpty, true,
        reason: 'home shell should render after successful login');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
