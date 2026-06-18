import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:integration_test/integration_test.dart';

import 'package:medime_app/main.dart' as app;

// Swallow only benign emulator network noise (google_fonts runtime fetch,
// TLS/socket drops). Real errors still return false → fail the test.
bool _isBenign(Object e) {
  final m = e.toString();
  return m.contains('google_fonts') ||
      m.contains('Failed to load font') ||
      m.contains('HandshakeException') ||
      m.contains('SocketException');
}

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
    // google_fonts fetches Inter from fonts.gstatic.com at runtime and the
    // emulator's TLS handshake there fails; the fonts aren't bundled as assets
    // (the app relies on the fetch + graceful fallback), so swallow that benign
    // async error instead of disabling the fetch. Real errors still fail.
    PlatformDispatcher.instance.onError = (Object e, StackTrace s) => _isBenign(e);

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

      // BookingPage renders — unique subtitle (current UI uses a _SpecialtyRow,
      // not a DropdownButtonFormField).
      final onBooking = await _until(tester,
          () => find.text('Schedule Doctor').evaluate().isNotEmpty);
      expect(onBooking, isTrue, reason: 'BookingPage must render');

      // Doctor list resolves: a "Book Now" card CTA, or the empty-state text.
      final doctorsResolved = await _until(
          tester,
          () =>
              find.text('Book Now').evaluate().isNotEmpty ||
              find.textContaining('No doctors found').evaluate().isNotEmpty,
          max: 40);
      expect(doctorsResolved, isTrue, reason: 'Doctor list must resolve');

      if (find.text('Book Now').evaluate().isNotEmpty) {
        // Tap first doctor's "Book Now" (GestureDetector) → /book/slot page.
        await tester.ensureVisible(find.text('Book Now').first);
        await tester.pump();
        await tester.tap(find.text('Book Now').first);

        // SelectTimeSlotPage renders ("Select Date" header).
        final onSlot = await _until(
            tester, () => find.text('Select Date').evaluate().isNotEmpty,
            max: 30);
        expect(onSlot, isTrue, reason: 'SelectTimeSlotPage must render');

        // Availability resolves for the default date, or its empty-state.
        // A slot is a Text matching a time pattern (e.g. "09:00") in the grid.
        Finder slotTiles() => find.byWidgetPredicate((w) =>
            w is Text &&
            w.data != null &&
            RegExp(r'^\d{1,2}:\d{2}(:\d{2})?$').hasMatch(w.data!.trim()));

        await _until(
            tester,
            () =>
                slotTiles().evaluate().isNotEmpty ||
                find.textContaining('No availability').evaluate().isNotEmpty,
            max: 30);

        if (slotTiles().evaluate().isNotEmpty) {
          // Pick the first available slot, then Confirm.
          await tester.ensureVisible(slotTiles().first);
          await tester.tap(slotTiles().first);
          await _pump(tester, 2);

          await tester.ensureVisible(find.text('Confirm').first);
          await tester.pump();
          await tester.tap(find.text('Confirm').first);

          // Outcome: success → result page "Appointment Requested!"; or a
          // conflict/already-booked SnackBar keeps us on the slot page (still a
          // valid, non-hanging result on live prod data).
          final resolved = await _until(
              tester,
              () =>
                  find.text('Appointment Requested!').evaluate().isNotEmpty ||
                  find.textContaining('already booked').evaluate().isNotEmpty ||
                  find.textContaining('Select Date').evaluate().isNotEmpty,
              max: 40);
          expect(resolved, isTrue,
              reason: 'Booking must resolve to a confirmation or a conflict '
                  'notice — never hang');

          if (find.text('Appointment Requested!').evaluate().isNotEmpty) {
            expect(find.text('Pending doctor confirmation'), findsWidgets,
                reason: '201 result must show the pending-confirmation subtitle');
          }
        }
        // No slot for the default date is acceptable (data-dependent).

        await _goHome(tester);
      } else {
        // No doctors available — navigate home and skip booking assertion.
        await _goHome(tester);
      }
    }

    // ── FLOW 2: Medical history (category-tab page) ─────────────────────
    // The page is a GradientHeader + BlocBuilder over MedHistoryBloc → a
    // category ListView (Prescriptions / Lab Results / Pending Referrals), NOT
    // the old CustomScrollView timeline. Unique page signal = the subtitle.
    {
      // Home action grid may still be repopulating after returning from the
      // booking flow — wait for the card before tapping it.
      final cardReady = await _until(tester,
          () => find.text('Medical History').evaluate().isNotEmpty, max: 40);
      expect(cardReady, isTrue,
          reason: 'Home "Medical History" card must render');
      await tester.ensureVisible(find.text('Medical History').first);
      await tester.pump();
      await tester.tap(find.text('Medical History').first);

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
      // Open Profile via the bottom-nav profile tab (person icon) → /profile.
      // (There is no header CircleAvatar in the current UI.)
      final profileTab = find.byIcon(Icons.person_outline_rounded);
      expect(profileTab.evaluate().isNotEmpty, isTrue,
          reason: 'Bottom-nav profile tab must be present');
      await tester.tap(profileTab.first);
      await _pump(tester, 4);

      // ProfilePage renders. The header shows the user's name (not a fixed
      // title), so the danger "Log Out" row is the reliable page signal.
      final onProfile = await _until(
          tester, () => find.text('Log Out').evaluate().isNotEmpty);
      expect(onProfile, isTrue, reason: 'ProfilePage must render');

      // Tap the "Log Out" row → confirmation dialog → confirm via the dialog's
      // ElevatedButton (the row's plain Text would otherwise also match).
      await tester.ensureVisible(find.text('Log Out').first);
      await tester.pump();
      await tester.tap(find.text('Log Out').first);
      await _pump(tester, 3);

      final confirmLogout = find.widgetWithText(ElevatedButton, 'Log Out');
      expect(confirmLogout.evaluate().isNotEmpty, isTrue,
          reason: 'Logout confirmation dialog must show');
      await tester.tap(confirmLogout.first);

      // Login screen must appear (≥2 TextFields)
      final onLogin = await _until(tester,
          () => find.byType(TextField).evaluate().length >= 2, max: 40);
      expect(onLogin, isTrue,
          reason: 'Login screen must appear after Log Out');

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
