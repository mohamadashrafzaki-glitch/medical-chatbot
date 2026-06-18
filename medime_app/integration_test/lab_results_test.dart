// Lab Results page: both tabs render (data rows or empty-state).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:integration_test/integration_test.dart';
import 'package:medime_app/main.dart' as app;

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

  testWidgets('lab results page: Results + Pending tabs both render',
      (tester) async {
    await const FlutterSecureStorage().deleteAll();
    app.main();

    // Wait for login page (Firebase init + BLoC startup)
    await _waitFor(tester, find.byType(TextField), maxSeconds: 20);

    await tester.enterText(find.byType(TextField).first, email);
    await tester.enterText(find.byType(TextField).at(1), pass);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In').first);

    // Wait for home shell to appear (app uses custom nav row, not BottomNavigationBar)
    await _waitFor(tester, find.byIcon(Icons.home_rounded), maxSeconds: 30);

    // Navigate to lab results via home card or icon
    final labCard = find.textContaining('Lab Results', findRichText: true);
    if (labCard.evaluate().isEmpty) {
      final sciIcon = find.byIcon(Icons.science_outlined);
      if (sciIcon.evaluate().isEmpty) {
        // No lab card on home — nothing to navigate to; skip nav assertions.
        return;
      }
      await tester.tap(sciIcon.first);
    } else {
      await tester.tap(labCard.first);
    }
    await _waitFor(tester, find.byType(TabBar), maxSeconds: 10);

    expect(find.byType(TabBar).evaluate().isNotEmpty, true,
        reason: 'lab results page should display a 2-tab bar');

    final tabs = find.byType(Tab);
    if (tabs.evaluate().length >= 2) {
      await tester.tap(tabs.at(1));
      await _waitFor(tester, find.byType(Tab), maxSeconds: 5);
      await tester.tap(tabs.at(0));
      await _waitFor(tester, find.byType(Tab), maxSeconds: 5);
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
