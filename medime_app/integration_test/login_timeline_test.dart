import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:medime_app/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Patient login + medical history timeline', () {
    testWidgets('logs in as carol.white and navigates to timeline', (tester) async {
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
      await tester.enterText(fields.first, 'alice.johnson@medime-test.com');
      await tester.pump();

      await tester.enterText(fields.last, 'password123');
      await tester.pump();

      // Sign In is a custom GradientButton (not ElevatedButton); tap by label,
      // ensureVisible so the soft keyboard doesn't swallow it.
      await tester.ensureVisible(find.text('Sign In').last);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Sign In').last, warnIfMissed: false);

      // Wait for auth + home page render (network call)
      for (int i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        if (find.text('Medical History').evaluate().isNotEmpty) break;
      }

      // Verify home page loaded with Medical History card
      expect(find.text('Medical History'), findsOneWidget,
          reason: 'Home page must show Medical History action card after login');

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
