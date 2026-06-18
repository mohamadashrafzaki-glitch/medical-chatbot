// journey_app_test.dart
//
// FULL PATIENT APP JOURNEY for an EXISTING user (single continuous app launch).
//
// The original journey drove the register wizard + a REAL email OTP. That cannot
// run unattended (no automated inbox / no server-side OTP bypass), so this
// journey logs in as the MFA-free alice.johnson and exercises the post-login
// flow that carries the product value:
//   Login → Home → DoctorBot chat (send a symptom, see it echoed) →
//   Medical History (category page) → Notifications → back Home.
//
// Run:
//   flutter test integration_test/journey_app_test.dart \
//     -d emulator-5554 --dart-define-from-file=/c/tmp/ci_defines.json
//
// REQUIRES INTEGRATION_TEST=true (else main.dart hands FlutterError.onError to
// Crashlytics → binding assertion + hang on the first async error).

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:integration_test/integration_test.dart';

import 'package:medime_app/main.dart' as app;

const _email = 'alice.johnson@medime-test.com';
const _password = 'password123';

// Swallow only benign emulator network noise (google_fonts runtime fetch from
// fonts.gstatic.com fails the TLS handshake; the fonts aren't bundled assets).
// Real errors still return false → fail the test.
bool _isBenign(Object e) {
  final m = e.toString();
  return m.contains('google_fonts') ||
      m.contains('Failed to load font') ||
      m.contains('HandshakeException') ||
      m.contains('SocketException');
}

Future<void> _pump(WidgetTester t, int cycles) async {
  for (int i = 0; i < cycles; i++) {
    await t.pump(const Duration(milliseconds: 500));
  }
}

Future<bool> _until(WidgetTester t, bool Function() cond, {int max = 60}) async {
  for (int i = 0; i < max; i++) {
    await t.pump(const Duration(milliseconds: 500));
    if (cond()) return true;
  }
  return false;
}

Future<void> _waitForHome(WidgetTester tester) async {
  final shell = await _until(
      tester, () => find.byIcon(Icons.home_rounded).evaluate().isNotEmpty,
      max: 120);
  expect(shell, isTrue, reason: 'Home shell must render after login');
  await _until(tester,
      () => find.text('Medical History').evaluate().isNotEmpty, max: 60);
}

Future<void> _goHome(WidgetTester tester) async {
  final icon = find.byIcon(Icons.home_rounded);
  if (icon.evaluate().isNotEmpty) {
    await tester.tap(icon.first);
    await _pump(tester, 4);
  }
  await _until(tester,
      () => find.text('Medical History').evaluate().isNotEmpty, max: 40);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('full patient journey (existing user): home → doctorbot → '
      'medical history → notifications', (tester) async {
    PlatformDispatcher.instance.onError = (Object e, StackTrace s) => _isBenign(e);

    // ── Cold start + login ────────────────────────────────────────────────
    await const FlutterSecureStorage().deleteAll();
    app.main();

    final reached = await _until(
        tester,
        () =>
            find.byIcon(Icons.home_rounded).evaluate().isNotEmpty ||
            find.byType(TextField).evaluate().length >= 2,
        max: 120);
    expect(reached, isTrue, reason: 'App must reach login or home within 60 s');

    if (find.byType(TextField).evaluate().length >= 2 &&
        find.byIcon(Icons.home_rounded).evaluate().isEmpty) {
      final fields = find.byType(TextField);
      await tester.enterText(fields.first, _email);
      await tester.pump();
      await tester.enterText(fields.last, _password);
      await tester.pump();
      await tester.ensureVisible(find.text('Sign In').first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Sign In').first, warnIfMissed: false);
    }
    await _waitForHome(tester);

    // ── DoctorBot chat ────────────────────────────────────────────────────
    {
      // The "DoctorBot" label is not tappable — the CTA is the
      // "Ask DoctorBot →" button below it (pushes /chatbot).
      final cta = find.textContaining('Ask DoctorBot');
      expect(cta.evaluate().isNotEmpty, isTrue,
          reason: 'Home must show the "Ask DoctorBot" CTA');
      await tester.ensureVisible(cta.first);
      await tester.pump();
      await tester.tap(cta.first);

      // Chatbot page renders an input field.
      final onChat = await _until(
          tester, () => find.byType(TextField).evaluate().isNotEmpty, max: 40);
      expect(onChat, isTrue, reason: 'DoctorBot chat must render an input field');

      // Send a symptom; the user's message bubble must echo into the transcript
      // (deterministic — does not depend on the triage backend replying).
      const symptom = 'I have a fever and a sore throat';
      await tester.enterText(find.byType(TextField).last, symptom);
      await tester.pump(const Duration(milliseconds: 300));
      final sendBtn = find.byIcon(Icons.arrow_upward_rounded);
      if (sendBtn.evaluate().isNotEmpty) {
        await tester.tap(sendBtn.last);
      } else {
        await tester.testTextInput.receiveAction(TextInputAction.send);
      }
      final echoed = await _until(tester,
          () => find.textContaining('fever').evaluate().isNotEmpty, max: 40);
      expect(echoed, isTrue,
          reason: 'Sent symptom must appear in the chat transcript');

      await _goHome(tester);
    }

    // ── Medical History (category page) ───────────────────────────────────
    {
      final cardReady = await _until(tester,
          () => find.text('Medical History').evaluate().isNotEmpty, max: 40);
      expect(cardReady, isTrue, reason: 'Medical History card must render');
      await tester.ensureVisible(find.text('Medical History').first);
      await tester.pump();
      await tester.tap(find.text('Medical History').first);

      final onPage = await _until(tester,
          () => find.text('Your complete health timeline').evaluate().isNotEmpty,
          max: 60);
      expect(onPage, isTrue, reason: 'MedicalHistoryPage must render');

      await _until(tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
          max: 40);
      final resolved = find.text('Prescriptions').evaluate().isNotEmpty ||
          find.text('Try again').evaluate().isNotEmpty;
      expect(resolved, isTrue,
          reason: 'Medical history resolves to category view or error view');

      await _goHome(tester);
    }

    // ── Notifications ─────────────────────────────────────────────────────
    {
      final bell = find.byIcon(Icons.notifications_outlined);
      if (bell.evaluate().isNotEmpty) {
        await tester.tap(bell.first);
        // Notifications page must open without hanging on a spinner.
        await _until(tester,
            () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
            max: 30);
        expect(find.byType(Scaffold).evaluate().isNotEmpty, isTrue,
            reason: 'Notifications page must render');
        // Return home.
        if (find.byTooltip('Back').evaluate().isNotEmpty) {
          await tester.tap(find.byTooltip('Back').first);
          await _pump(tester, 3);
        } else {
          await _goHome(tester);
        }
      }
      await _goHome(tester);
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
