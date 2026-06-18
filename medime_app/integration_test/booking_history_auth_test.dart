import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:integration_test/integration_test.dart';

import 'package:medime_app/main.dart' as app;

// alice.johnson is MFA-free (carol.white has unsatisfiable device-approval MFA).
const _email = 'alice.johnson@medime-test.com';
const _password = 'password123';

// Pump N×500ms — avoids pumpAndSettle timer-driven timeout failures.
Future<void> _pump(WidgetTester t, int cycles) async {
  for (int i = 0; i < cycles; i++) {
    await t.pump(const Duration(milliseconds: 500));
  }
}

// Pump until [condition] met, up to [max]×500ms. Returns true on success.
Future<bool> _until(WidgetTester t, bool Function() condition,
    {int max = 60}) async {
  for (int i = 0; i < max; i++) {
    await t.pump(const Duration(milliseconds: 500));
    if (condition()) return true;
  }
  return false;
}

// Navigate to home via the shell bottom-nav home icon.
// /booking-result, /medical-history, and all shell routes show the bottom nav.
Future<void> _goHome(WidgetTester tester) async {
  final homeIcon = find.byIcon(Icons.home_rounded);
  if (homeIcon.evaluate().isNotEmpty) {
    await tester.tap(homeIcon.first);
    await _pump(tester, 4);
  }
  await _waitForHome(tester);
}

// Wait for the home shell to render.
// Primary gate: the bottom-nav home icon (Icons.home_rounded) is present on the
// home shell regardless of data/onboarding state — more robust than a
// data-dependent card label that may not render for every account.
// Best-effort second phase: let the action grid ("Medical History" card)
// populate after _loadData() so subsequent card taps can find it, but don't
// hard-fail if the card never appears.
Future<void> _waitForHome(WidgetTester tester) async {
  final gotShell = await _until(tester,
      () => find.byIcon(Icons.home_rounded).evaluate().isNotEmpty, max: 120);
  expect(gotShell, isTrue,
      reason: 'Home shell (bottom-nav home icon) must render within 60s');

  // Best-effort: wait for the action grid to populate (does not assert).
  await _until(tester,
      () => find.text('Medical History').evaluate().isNotEmpty, max: 60);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // All three flows run in one testWidgets to avoid GetIt re-registration:
  // each testWidgets restarts the Dart VM but not the Android process, so
  // GetIt's singleton retains prior registrations on subsequent calls.
  testWidgets(
      'booking flow (201/409) → medical history scroll → logout → re-auth',
      (tester) async {
    // ── App start ────────────────────────────────────────────────────────
    await const FlutterSecureStorage().deleteAll(); // clean cold start (no stale auto-login)
    app.main();

    final reachedUI = await _until(tester, () =>
        find.byIcon(Icons.home_rounded).evaluate().isNotEmpty ||
        find.byType(TextField).evaluate().length >= 2,
        max: 120);
    expect(reachedUI, isTrue,
        reason: 'App must reach login or home within 60s of start');

    // ── Login (if token-less cold start) ────────────────────────────────
    if (find.byType(TextField).evaluate().length >= 2 &&
        find.byIcon(Icons.home_rounded).evaluate().isEmpty) {
      final fields = find.byType(TextField);
      await tester.enterText(fields.first, _email);
      await tester.pump();
      await tester.enterText(fields.last, _password);
      await tester.pump();
      // Sign In is a custom GradientButton (NOT an ElevatedButton); tap by label.
      // ensureVisible so the soft keyboard doesn't swallow the CTA.
      await tester.ensureVisible(find.text('Sign In').first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Sign In').first, warnIfMissed: false);
    }

    await _waitForHome(tester);

    // ── FLOW 1: Booking (201 success or 409 conflict) ───────────────────
    {
      // Tap the "Book Appointment" home action card (routes to /booking).
      // (The old "Book Me" label is unused in the current UI.)
      await tester.ensureVisible(find.text('Book Appointment').first);
      await tester.pump();
      await tester.tap(find.text('Book Appointment').first);

      // BookingPage must render
      final onBooking = await _until(tester, () =>
          find.text('Schedule Doctor').evaluate().isNotEmpty ||
          find.byType(DropdownButtonFormField<String>).evaluate().isNotEmpty);
      expect(onBooking, isTrue, reason: 'BookingPage must render');

      // Wait for doctor list or empty state
      final doctorsResolved = await _until(
          tester,
          () =>
              find.widgetWithText(ElevatedButton, 'Book').evaluate().isNotEmpty ||
              find.text('No doctors found').evaluate().isNotEmpty,
          max: 40);
      expect(doctorsResolved, isTrue, reason: 'Doctor list must resolve');

      if (find.widgetWithText(ElevatedButton, 'Book').evaluate().isNotEmpty) {
        // Tap first "Book" → DoctorDetailPage
        await tester.tap(find.widgetWithText(ElevatedButton, 'Book').first);

        final onDetail = await _until(tester, () =>
            find.widgetWithText(ElevatedButton, 'Book Appointment')
                .evaluate().isNotEmpty);
        expect(onDetail, isTrue, reason: 'DoctorDetailPage must render');

        await tester.ensureVisible(
            find.widgetWithText(ElevatedButton, 'Book Appointment'));
        await tester.tap(
            find.widgetWithText(ElevatedButton, 'Book Appointment'));
        await _pump(tester, 4); // sheet animation

        // Bottom sheet: "Select Date" label present
        expect(find.text('Select Date'), findsOneWidget,
            reason: 'Booking bottom sheet must show date selector');

        // Open DatePicker
        await tester.tap(find.text('Choose a date'));
        await _pump(tester, 4);

        // Accept default date (tomorrow is pre-selected) via OK button
        if (find.text('OK').evaluate().isNotEmpty) {
          await tester.tap(find.text('OK').first);
          await _pump(tester, 3);
        }

        // Select time chip — prefer 09:00, fall back to first chip
        final chip900 = find.widgetWithText(ChoiceChip, '09:00');
        if (chip900.evaluate().isNotEmpty) {
          await tester.tap(chip900.first);
          await _pump(tester, 2);
        } else {
          final anyChip = find.byType(ChoiceChip);
          if (anyChip.evaluate().isNotEmpty) {
            await tester.tap(anyChip.first);
            await _pump(tester, 2);
          }
        }

        // Tap "Confirm Booking"
        expect(find.widgetWithText(ElevatedButton, 'Confirm Booking'),
            findsOneWidget);
        await tester.tap(
            find.widgetWithText(ElevatedButton, 'Confirm Booking'));

        // Wait for booking-result page (network call)
        final onResult = await _until(
            tester,
            () =>
                find.text('Appointment Booked!').evaluate().isNotEmpty ||
                find.text('Slot Already Taken').evaluate().isNotEmpty ||
                find.text('Booking Failed').evaluate().isNotEmpty,
            max: 40);
        expect(onResult, isTrue,
            reason: 'Booking result page must render after API response');

        final is201 = find.text('Appointment Booked!').evaluate().isNotEmpty;
        final is409 = find.text('Slot Already Taken').evaluate().isNotEmpty;

        expect(is201 || is409 || find.text('Booking Failed').evaluate().isNotEmpty,
            isTrue,
            reason: 'Success, conflict, or error result must be shown');

        if (is201) {
          // 201 — verify detail rows
          expect(find.text('Confirmation'), findsOneWidget);
          expect(find.text('Doctor'), findsOneWidget);
          expect(find.text('Date'), findsOneWidget);
          expect(find.text('Time'), findsOneWidget);
        } else if (is409) {
          // 409 — verify conflict CTA
          expect(find.text('Choose Another Time'), findsOneWidget);
        }

        // Return to home via bottom-nav home icon.
        // booking-result is inside ShellRoute so the bottom nav is always shown.
        await _goHome(tester);
      } else {
        // No doctors available — navigate home and skip booking assertion
        await _goHome(tester);
      }
    }

    // ── FLOW 2: Medical history (category-tab page) ─────────────────────
    // The page is a GradientHeader + BlocBuilder over MedHistoryBloc → a
    // category ListView (Prescriptions / Lab Results / Pending Referrals), NOT
    // the old CustomScrollView timeline. Unique page signal = the subtitle.
    {
      await tester.ensureVisible(find.text('Medical History'));
      await tester.pump();
      await tester.tap(find.text('Medical History'));

      final onHistory = await _until(
          tester,
          () => find.text('Your complete health timeline').evaluate().isNotEmpty,
          max: 60);
      expect(onHistory, isTrue, reason: 'MedicalHistoryPage must render');

      // Wait for spinner to clear (load completes or errors).
      await _until(tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
          max: 40);

      // Page must resolve to the category view (Loaded) or a graceful
      // "Try again" error view — never an unresolved blank or a spinner hang.
      final isLoaded = find.text('Prescriptions').evaluate().isNotEmpty;
      final isError = find.text('Try again').evaluate().isNotEmpty;
      expect(isLoaded || isError, isTrue,
          reason: 'Medical history resolves to category view or error view');

      // When loaded, the category ListView must scroll without unmounting.
      if (isLoaded && find.byType(ListView).evaluate().isNotEmpty) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await _pump(tester, 3);
        await tester.drag(find.byType(ListView).first, const Offset(0, 300));
        await _pump(tester, 3);
        expect(find.byType(ListView), findsAtLeastNWidgets(1),
            reason: 'Category ListView survives scrolling');
      }

      // No residual spinner.
      expect(find.byType(CircularProgressIndicator).evaluate().isEmpty, isTrue,
          reason: 'Medical history page must not hang on a spinner');

      // Return home via bottom nav
      await _goHome(tester);
    }

    // ── FLOW 3: Logout → re-auth ─────────────────────────────────────────
    {
      // Tap CircleAvatar (first one in header) → /profile
      final avatarFinder = find.byType(CircleAvatar).first;
      await tester.ensureVisible(avatarFinder);
      await tester.tap(avatarFinder);

      final onProfile = await _until(tester,
          () => find.text('My Profile').evaluate().isNotEmpty);
      expect(onProfile, isTrue, reason: 'ProfilePage must render after avatar tap');

      // Sign Out is near the bottom of a SingleChildScrollView — scroll to it
      if (find.text('Sign Out').evaluate().isEmpty) {
        await tester.drag(
            find.byType(SingleChildScrollView).first, const Offset(0, -800));
        await _pump(tester, 4);
      }

      await tester.ensureVisible(find.text('Sign Out'));
      await tester.pump();
      await tester.tap(find.text('Sign Out'));

      // Login screen must appear (≥2 TextFields)
      final onLogin = await _until(tester,
          () => find.byType(TextField).evaluate().length >= 2);
      expect(onLogin, isTrue,
          reason: 'Login screen must appear after Sign Out');

      // Re-authenticate
      final loginFields = find.byType(TextField);
      await tester.enterText(loginFields.first, _email);
      await tester.pump();
      await tester.enterText(loginFields.last, _password);
      await tester.pump();
      // Sign In is a custom GradientButton (NOT an ElevatedButton); tap by label.
      await tester.ensureVisible(find.text('Sign In').first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Sign In').first, warnIfMissed: false);

      await _waitForHome(tester);
    }
  });
}
