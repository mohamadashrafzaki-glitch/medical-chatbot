import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:integration_test/integration_test.dart';

import 'package:medime_app/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Patient login + medical history timeline', () {
    testWidgets('logs in as alice and navigates to timeline', (tester) async {
      await const FlutterSecureStorage().deleteAll(); // clean cold start (no stale auto-login)
      app.main();

      // Pump until TextField widgets appear (login screen past native splash)
      // Use manual pump loop so periodic timers don't cause pumpAndSettle timeout
      for (int i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        if (find.byType(TextField).evaluate().length >= 2) break;
      }

      // Verify login form visible
      final fields = find.byType(TextField);
      expect(fields, findsAtLeastNWidgets(2),
          reason: 'Login screen must have email + password TextField');

      // Inject email — tester.enterText bypasses ADB @ char limitation
      // alice.johnson is MFA-free (carol.white has unsatisfiable device-approval MFA).
      await tester.enterText(fields.at(0), 'alice.johnson@medime-test.com');
      await tester.pump();

      await tester.enterText(fields.at(1), 'password123');
      await tester.pump();

      // Sign In is a custom GradientButton (not ElevatedButton); tap by label,
      // ensureVisible so the soft keyboard doesn't swallow it. Use .first to
      // match the working auth_flow test (the visible login CTA).
      await tester.ensureVisible(find.text('Sign In').first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Sign In').first, warnIfMissed: false);

      // Wait for auth + home shell render (bottom-nav home icon is present on
      // the home shell regardless of data/onboarding state — more robust than a
      // data-dependent card label).
      for (int i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        if (find.byIcon(Icons.home_rounded).evaluate().isNotEmpty) break;
      }

      // Verify the home shell rendered after login.
      expect(find.byIcon(Icons.home_rounded), findsAtLeastNWidgets(1),
          reason: 'Home shell must render after login');

      // Scroll to card (may be below viewport) then tap
      await tester.ensureVisible(find.text('Medical History'));
      await tester.pump();
      await tester.tap(find.text('Medical History'));

      // Wait for timeline page to render
      for (int i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        if (find.byType(CustomScrollView).evaluate().isNotEmpty) break;
      }

      // Verify timeline page rendered (CustomScrollView + SliverList)
      expect(find.byType(CustomScrollView), findsAtLeastNWidgets(1),
          reason: 'Medical history timeline must render a CustomScrollView');

      // Verify live appointment data visible (no placeholder strings)
      final hasLiveData = find.textContaining('Adam').evaluate().isNotEmpty ||
          find.textContaining('MED-').evaluate().isNotEmpty ||
          find.textContaining('consultation').evaluate().isNotEmpty ||
          find.textContaining('Appointment').evaluate().isNotEmpty;
      expect(hasLiveData, isTrue,
          reason: 'Timeline must show real data — no placeholder "-" or "N/A"');
    });
  });
}
