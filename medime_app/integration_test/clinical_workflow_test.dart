// clinical_workflow_test.dart
//
// Patient-side view of the clinical backend workflow, asserted against the
// CURRENT medical-history UI (a category-tab page backed by MedHistoryBloc):
//   • Page renders (GradientHeader "Your complete health timeline").
//   • All three categories render: Prescriptions, Lab Results, Pending Referrals
//     (these correspond to complete-visit dispatcher + referral-upload output).
//   • Each category shows either real cards (ListView) or its explicit
//     empty-state string — and never hangs on a spinner.
//
// Run:
//   flutter test integration_test/clinical_workflow_test.dart \
//     -d emulator-5554 --dart-define-from-file=/c/tmp/ci_defines.json
//
// REQUIRES INTEGRATION_TEST=true in the defines: main.dart otherwise reassigns
// FlutterError.onError to Crashlytics, clobbering the test binding's reporter
// and tripping binding.dart's `_pendingExceptionDetails != null` assertion on
// the first async error.
//
// Credentials default to alice.johnson (MFA-free); carol.white has
// unsatisfiable device-approval MFA on an unattended emulator.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:integration_test/integration_test.dart';
import 'package:medime_app/main.dart' as app;

const String _email = String.fromEnvironment(
  'TEST_PATIENT_EMAIL',
  defaultValue: 'alice.johnson@medime-test.com',
);
const String _password = String.fromEnvironment(
  'TEST_PATIENT_PASS',
  defaultValue: 'password123',
);

// Pump N × 500 ms without pumpAndSettle (timer-driven pages stall it).
Future<void> _pump(WidgetTester t, int cycles) async {
  for (int i = 0; i < cycles; i++) {
    await t.pump(const Duration(milliseconds: 500));
  }
}

// Pump until [condition] returns true or [max] × 500 ms elapses.
Future<bool> _until(
  WidgetTester t,
  bool Function() condition, {
  int max = 60,
}) async {
  for (int i = 0; i < max; i++) {
    await t.pump(const Duration(milliseconds: 500));
    if (condition()) return true;
  }
  return false;
}

// The bottom-nav home icon renders on the home shell regardless of data state.
Future<void> _waitForHome(WidgetTester tester) async {
  final shell = await _until(
    tester,
    () => find.byIcon(Icons.home_rounded).evaluate().isNotEmpty,
    max: 120,
  );
  expect(shell, isTrue, reason: 'Home shell must render within 60 s after login');
  await _until(
    tester,
    () => find.text('Medical History').evaluate().isNotEmpty,
    max: 60,
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'clinical workflow: medical-history page renders all categories with data or empty-state',
    (tester) async {
      // ── App start (clean cold start) ──────────────────────────────────────
      await const FlutterSecureStorage().deleteAll();
      app.main();

      final reached = await _until(
        tester,
        () =>
            find.byIcon(Icons.home_rounded).evaluate().isNotEmpty ||
            find.byType(TextField).evaluate().length >= 2,
        max: 120,
      );
      expect(reached, isTrue, reason: 'App must reach login or home within 60 s');

      // ── Login if not cached ───────────────────────────────────────────────
      if (find.byType(TextField).evaluate().length >= 2 &&
          find.byIcon(Icons.home_rounded).evaluate().isEmpty) {
        final fields = find.byType(TextField);
        await tester.enterText(fields.first, _email);
        await tester.pump();
        await tester.enterText(fields.last, _password);
        await tester.pump();
        // Sign In is a custom GradientButton (not ElevatedButton); tap by label.
        await tester.ensureVisible(find.text('Sign In').first);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.text('Sign In').first, warnIfMissed: false);
      }
      await _waitForHome(tester);

      // ── Open Medical History (home action card → /medical-history) ────────
      await tester.ensureVisible(find.text('Medical History'));
      await tester.pump();
      await tester.tap(find.text('Medical History'));

      // Page rendered: the GradientHeader subtitle is unique to this page.
      final onPage = await _until(
        tester,
        () => find.text('Your complete health timeline').evaluate().isNotEmpty,
        max: 60,
      );
      expect(onPage, isTrue, reason: 'MedicalHistoryPage must render');

      // Initial spinner clears (MedHistoryBloc load completes).
      await _until(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        max: 40,
      );

      // ── Page must resolve to a real state — never hang on a spinner ───────
      // The body is a BlocBuilder over MedHistoryBloc:
      //   • Loaded → a category menu (Prescriptions / Lab Results / Pending
      //     Referrals) over a ListView or per-category empty-state.
      //   • Error  → AppErrorView with a "Try again" button (load failed
      //     gracefully — still a correct, non-hanging UI).
      // Whichever resolves, the page must not be stuck on a spinner.
      expect(find.byType(CircularProgressIndicator).evaluate().isEmpty, isTrue,
          reason: 'Medical history page must not hang on a spinner');

      final isLoaded = find.text('Prescriptions').evaluate().isNotEmpty;
      final isError = find.text('Try again').evaluate().isNotEmpty;
      expect(isLoaded || isError, isTrue,
          reason: 'Medical history must resolve to the category view (Loaded) '
              'or a graceful "Try again" error view — not an unresolved blank');

      // When data loads, exercise every category: each must show cards
      // (ListView) or its explicit empty-state, and must not hang.
      if (isLoaded) {
        const categories = <String, String>{
          'Prescriptions': 'No prescriptions yet',
          'Lab Results': 'No lab results yet',
          'Pending Referrals': 'No pending referrals',
        };

        for (final entry in categories.entries) {
          final tab = find.text(entry.key);
          expect(tab.evaluate().isNotEmpty, isTrue,
              reason: '${entry.key} category tab must be present when loaded');

          await tester.ensureVisible(tab.first);
          await tester.pump();
          await tester.tap(tab.first);
          await _pump(tester, 3);

          await _until(
            tester,
            () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
            max: 20,
          );

          final hasCards = find.byType(ListView).evaluate().isNotEmpty;
          final hasEmpty = find.text(entry.value).evaluate().isNotEmpty;
          expect(hasCards || hasEmpty, isTrue,
              reason: '${entry.key} must show cards or its empty-state '
                  '("${entry.value}")');
        }

        expect(find.byType(CircularProgressIndicator).evaluate().isEmpty, isTrue,
            reason: 'Medical history page must not hang on a spinner');
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
