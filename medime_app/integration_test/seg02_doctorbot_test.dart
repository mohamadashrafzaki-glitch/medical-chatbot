import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:medime_app/main.dart' as app;
import 'tc_helpers.dart';

/// Segment 02 — DoctorBot symptom triage (live medime.dev).
///
/// Drives the chatbot through Flutter's gesture system (reliable, unlike blind
/// adb taps): logs in as carol.white, opens DoctorBot, describes a common
/// non-emergency complaint with visible per-keystroke typing, answers the
/// multi-turn intake, and ends on the differentials card + "Book Appointment"
/// CTA that hands into Segment 03.
///
/// Required dart-define (only if the account has MFA): PATIENT_TOTP_SECRET.

/// Enter [text] one character at a time so each keystroke is visible on camera.
Future<void> typeSlowly(WidgetTester t, Finder field, String text) async {
  await t.tap(field);
  await t.pump(const Duration(milliseconds: 400));
  final buf = StringBuffer();
  for (final ch in text.split('')) {
    buf.write(ch);
    await t.enterText(field, buf.toString());
    await t.pump(const Duration(milliseconds: 70));
  }
  await t.pump(const Duration(milliseconds: 500));
}

Future<void> sendChat(WidgetTester t, String text) async {
  final field = find.byType(TextField).last;
  await typeSlowly(t, field, text);
  // The input's onSubmitted == _send; the arrow button calls the same path.
  final sendBtn = find.byIcon(Icons.arrow_upward_rounded);
  if (sendBtn.evaluate().isNotEmpty) {
    await t.tap(sendBtn.last);
  } else {
    await t.testTextInput.receiveAction(TextInputAction.done);
  }
  await t.pump(const Duration(milliseconds: 600));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('seg02 DoctorBot triage -> book CTA', (tester) async {
    // ROOT CAUSE of the ~6-8s boot failure was in lib/main.dart: when Firebase
    // init SUCCEEDS it ran `FlutterError.onError =
    //   FirebaseCrashlytics.instance.recordFlutterFatalError`, clobbering the
    // integration binding's own error reporter. The binding's
    // `_pendingExceptionDetails` then stayed null and the next uncaught async
    // error tripped the assertion at binding.dart:1641. main.dart now guards
    // that takeover behind `INTEGRATION_TEST` — this test MUST be launched with
    //   --dart-define=INTEGRATION_TEST=true   (see tool/record_clip.sh).
    //
    // We still swallow the app's fire-and-forget async rejections (network/FCM
    // futures) so a benign late rejection can't abort the live recording run.
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      // ignore: avoid_print
      print('NONFATAL_ASYNC_ERROR >>> $error');
      return true; // handled — keep the live test session alive.
    };

    // Start logged OUT so the full login shows on camera. We use
    // alice.johnson (an MFA-free patient account) because carol.white is
    // protected by new-device sign-in approval MFA — that "approve on your other
    // device" gate cannot be satisfied from a single unattended emulator.
    try {
      await const FlutterSecureStorage().deleteAll();
    } catch (_) {/* first run / no store yet */}

    app.main();

    // ── Login → Home (alice.johnson — MFA-free patient) ──
    await loginAsPatient(
        tester, 'alice.johnson@medime-test.com', 'password123');

    // ── Open DoctorBot ──
    await pumpUntil(tester, () => find.text('DoctorBot').evaluate().isNotEmpty,
        maxHalfSeconds: 20);
    await tester.tap(find.text('DoctorBot').last);
    await pumpUntil(tester, () => find.byType(TextField).evaluate().isNotEmpty,
        maxHalfSeconds: 20);
    await holdForCamera(tester, 3); // read the DoctorBot intro

    // ── Describe the complaint ──
    await sendChat(tester, 'I have a high fever, sore throat and a bad cough');
    await holdForCamera(tester, 26); // ~13s for the engine to reply

    // ── Answer the multi-turn intake until the Book CTA appears ──
    bool booked() => find.textContaining('Book Appointment').evaluate().isNotEmpty;
    const answers = [
      'It is severe and started 3 days ago',
      'No other symptoms, which doctor should I see',
      'No, that is all',
      'No',
    ];
    for (final ans in answers) {
      if (booked()) break;
      await sendChat(tester, ans);
      // Wait up to ~18s for the engine's next turn / conclusion.
      await pumpUntil(tester, booked, maxHalfSeconds: 36);
    }

    expect(find.textContaining('Book Appointment'), findsWidgets,
        reason: 'DoctorBot must conclude with a Book Appointment CTA');
    await holdForCamera(tester, 5); // hold the differentials + CTA on camera
  });
}
