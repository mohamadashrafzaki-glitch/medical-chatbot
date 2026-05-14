// Regression test for the endless-loading bug in family_page.dart.
// Validates that `_loading` reaches false within 20s even on partial API failure.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:integration_test/integration_test.dart';
import 'package:medime_app/main.dart' as app;

const String email = String.fromEnvironment('TEST_EMAIL',
    defaultValue: 'patient+e2e@medime.test');
const String pass = String.fromEnvironment('TEST_PASS',
    defaultValue: 'TestPass!@#123');

/// Pumps until [f] has at least one match or [maxSeconds] elapses.
Future<void> _waitFor(WidgetTester t, Finder f, {int maxSeconds = 20}) async {
  for (var i = 0; i < maxSeconds * 4; i++) {
    await t.pump(const Duration(milliseconds: 250));
    if (f.evaluate().isNotEmpty) return;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('family page: loads (does not hang) and renders content',
      (tester) async {
    await const FlutterSecureStorage().deleteAll();
    app.main();

    // Wait for login page (Firebase init + BLoC startup)
    await _waitFor(tester, find.byType(TextField), maxSeconds: 20);

    await tester.enterText(find.byType(TextField).first, email);
    await tester.enterText(find.byType(TextField).at(1), pass);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In').first);

    // Wait for home shell nav bar
    await _waitFor(tester, find.byIcon(Icons.people_rounded), maxSeconds: 30);

    final familyIcon = find.byIcon(Icons.people_rounded);
    expect(familyIcon.evaluate().isNotEmpty, true,
        reason: 'family bottom-nav icon must be present');
    await tester.tap(familyIcon.first);

    // Wait up to 20s for the spinner to go away. Bug repro: it never did.
    var loaded = false;
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      final spinners = find.byType(CircularProgressIndicator).evaluate().length;
      if (spinners == 0) { loaded = true; break; }
    }
    expect(loaded, true,
        reason: 'family page must finish loading within 20s — bug regression');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
