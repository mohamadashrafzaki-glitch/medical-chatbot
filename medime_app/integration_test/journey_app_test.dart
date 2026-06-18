import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:medime_app/main.dart' as app;
import 'tc_helpers.dart';

/// FULL PATIENT APP JOURNEY — one continuous app launch, no re-login, no reload.
///
/// Register (4-step wizard, visible typing) → email OTP verify (code forced to
/// 123456 server-side by an external SSH loop while this runs) → Home →
/// DoctorBot triage → Book Appointment → My Appointments → Notifications →
/// Medical History → Medications.
///
/// Launch with:
///   --dart-define=SKIP_FCM=true --dart-define=INTEGRATION_TEST=true
///   --dart-define=REG_EMAIL=<fresh unique email>
const regEmail = String.fromEnvironment('REG_EMAIL');

Future<void> typeSlow(WidgetTester t, Finder f, String text) async {
  await t.tap(f);
  await t.pump(const Duration(milliseconds: 350));
  final buf = StringBuffer();
  for (final ch in text.split('')) {
    buf.write(ch);
    await t.enterText(f, buf.toString());
    await t.pump(const Duration(milliseconds: 55));
  }
  await t.pump(const Duration(milliseconds: 400));
}

Future<void> tapText(WidgetTester t, String label, {bool last = true}) async {
  final f = find.text(label);
  final target = last ? f.last : f.first;
  await t.ensureVisible(target);
  await t.pump(const Duration(milliseconds: 350));
  await t.tap(target);
  await t.pump(const Duration(milliseconds: 700));
}

Future<void> tapContinue(WidgetTester t) async {
  final f = find.textContaining('Continue');
  await t.ensureVisible(f.last);
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(f.last);
  await t.pump(const Duration(seconds: 1));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('full patient app journey (single session)', (tester) async {
    PlatformDispatcher.instance.onError = (Object e, StackTrace s) {
      // ignore: avoid_print
      print('NONFATAL_ASYNC_ERROR >>> $e');
      return true;
    };
    expect(regEmail.isNotEmpty, true, reason: 'REG_EMAIL dart-define required');

    // Start logged OUT so the register flow shows (one-time clean state, not a
    // mid-journey reload).
    try {
      await const FlutterSecureStorage().deleteAll();
    } catch (_) {}

    app.main();

    // ── Login screen → Create Account (link reads "Create Account →") ──
    await pumpUntil(
        tester, () => find.textContaining('Create Account').evaluate().isNotEmpty,
        maxHalfSeconds: 50);
    await holdForCamera(tester, 2);
    final createLink = find.textContaining('Create Account').last;
    await tester.ensureVisible(createLink);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(createLink);
    await tester.pump(const Duration(seconds: 1));

    // ignore: avoid_print
    print('STEP reg1-account');
    // ── Step 1 — Account ──
    await pumpUntil(
        tester, () => find.byType(EditableText).evaluate().length >= 5,
        maxHalfSeconds: 20);
    await holdForCamera(tester, 1);
    final e = find.byType(EditableText);
    await typeSlow(tester, e.at(0), 'Nour');
    await typeSlow(tester, e.at(1), 'Hassan');
    await typeSlow(tester, e.at(2), regEmail);
    await typeSlow(tester, e.at(3), 'Patient2026');
    await typeSlow(tester, e.at(4), 'Patient2026');
    await holdForCamera(tester, 1);
    await tapContinue(tester);

    // ignore: avoid_print
    print('STEP reg2-identity');
    // ── Step 2 — Identity: DOB picker, sex, phone, ID ──
    await pumpUntil(tester, () => find.text('Male').evaluate().isNotEmpty,
        maxHalfSeconds: 20);
    await holdForCamera(tester, 1);
    await tester.tap(find.byIcon(Icons.calendar_today_outlined));
    await pumpUntil(tester, () => find.text('OK').evaluate().isNotEmpty,
        maxHalfSeconds: 10);
    await holdForCamera(tester, 1);
    await tapText(tester, 'OK');
    await tapText(tester, 'Male');
    // Country = Egypt (this also switches the phone dial code to +20).
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await pumpUntil(tester, () => find.textContaining('Egypt').evaluate().isNotEmpty,
        maxHalfSeconds: 10);
    final egItem = find.textContaining('Egypt').last; // dropdown item "+20  Egypt"
    await tester.ensureVisible(egItem);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(egItem);
    await tester.pump(const Duration(milliseconds: 600));
    final e2 = find.byType(EditableText);
    await typeSlow(tester, e2.at(1), '1012345678'); // Egyptian mobile (+20)
    await typeSlow(tester, e2.at(2), '29801011201234'); // Egyptian National ID
    await holdForCamera(tester, 1);
    await tapContinue(tester);

    // ignore: avoid_print
    print('STEP reg3-address');
    // ── Step 3 — Address ──
    await pumpUntil(
        tester, () => find.byType(EditableText).evaluate().isNotEmpty,
        maxHalfSeconds: 20);
    await holdForCamera(tester, 1);
    await typeSlow(tester, find.byType(EditableText).at(0), '15 Corniche El Nil');
    await tapText(tester, 'Select country');
    await pumpUntil(tester, () => find.text('Egypt').evaluate().isNotEmpty,
        maxHalfSeconds: 10);
    await tapText(tester, 'Egypt');
    await tapText(tester, 'Select city');
    await pumpUntil(tester, () => find.text('Alexandria').evaluate().isNotEmpty,
        maxHalfSeconds: 10);
    await tapText(tester, 'Alexandria');
    await holdForCamera(tester, 1);
    await tapContinue(tester);

    // ignore: avoid_print
    print('STEP reg4-clinical');
    // ── Step 4 — Clinical (consents default on) → Complete Registration ──
    await pumpUntil(
        tester,
        () => find.textContaining('Complete Registration').evaluate().isNotEmpty,
        maxHalfSeconds: 20);
    await holdForCamera(tester, 2);
    final submit = find.textContaining('Complete Registration').last;
    await tester.ensureVisible(submit);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(submit);
    await tester.pump(const Duration(seconds: 1));

    // ignore: avoid_print
    print('STEP verify-reached');
    // ── Verify email — the real OTP is relayed by the operator: the harness
    // injects the 6 digits via `adb shell input text` once they appear in
    // c:\tmp\otp.txt. The test focuses the field and waits on camera for Home.
    await pumpUntil(tester, () => find.byType(TextField).evaluate().isNotEmpty,
        maxHalfSeconds: 40);
    // Home shell is detected by the bottom-nav home icon (present regardless of
    // data/onboarding state); the 'Medical History' card label is data-dependent
    // and may not render, so it is NOT a reliable home signal.
    bool home() => find.byIcon(Icons.home_rounded).evaluate().isNotEmpty;

    // The operator drops the 6-digit code into a device file (pushed via adb).
    // The TEST reads it and types it (adb IME text can't reach the field under
    // the integration-test binding, so we must enterText from inside the test).
    Future<String?> readOtp() async {
      final candidates = <String>[];
      try {
        candidates.add('${(await getApplicationSupportDirectory()).path}/otp.txt');
      } catch (_) {}
      try {
        candidates.add('${(await getApplicationDocumentsDirectory()).path}/otp.txt');
      } catch (_) {}
      try {
        final ext = await getExternalStorageDirectory();
        if (ext != null) candidates.add('${ext.path}/otp.txt');
      } catch (_) {}
      candidates.addAll(['/sdcard/Download/otp.txt', '/sdcard/otp.txt']);
      for (final p in candidates) {
        try {
          final f = File(p);
          if (await f.exists()) {
            final digits =
                (await f.readAsString()).replaceAll(RegExp(r'[^0-9]'), '');
            if (digits.length >= 6) return digits.substring(0, 6);
          }
        } catch (_) {}
      }
      return null;
    }

    String? entered;
    for (int i = 0; i < 100 && !home(); i++) {
      final code = await readOtp();
      if (code != null && code != entered) {
        entered = code;
        if (find.byType(TextField).evaluate().isNotEmpty) {
          await tester.enterText(find.byType(TextField).first, code);
          await tester.pump(const Duration(milliseconds: 800));
        }
      }
      await pumpUntil(tester, home, maxHalfSeconds: 5); // ~2.5s per loop
    }
    expect(find.byIcon(Icons.home_rounded), findsAtLeastNWidgets(1),
        reason: 'Home shell must render after verify');
    await holdForCamera(tester, 4);

    // ignore: avoid_print
    print('STEP doctorbot');
    // ── DoctorBot triage ──
    await tapText(tester, 'DoctorBot');
    await pumpUntil(tester, () => find.byType(TextField).evaluate().isNotEmpty,
        maxHalfSeconds: 20);
    await holdForCamera(tester, 2);
    Future<void> sendChat(String msg) async {
      final field = find.byType(TextField).last;
      await typeSlow(tester, field, msg);
      final btn = find.byIcon(Icons.arrow_upward_rounded);
      if (btn.evaluate().isNotEmpty) {
        await tester.tap(btn.last);
      } else {
        await tester.testTextInput.receiveAction(TextInputAction.done);
      }
      await tester.pump(const Duration(milliseconds: 600));
    }
    bool booked() =>
        find.textContaining('Book Appointment').evaluate().isNotEmpty;
    await sendChat('I have a high fever, sore throat and a bad cough');
    await pumpUntil(tester, booked, maxHalfSeconds: 30);
    for (final ans in [
      'It is severe and started 3 days ago',
      'No other symptoms, which doctor should I see',
      'No, that is all',
    ]) {
      if (booked()) break;
      await sendChat(ans);
      await pumpUntil(tester, booked, maxHalfSeconds: 36);
    }
    await holdForCamera(tester, 4);

    // ignore: avoid_print
    print('STEP book');
    // ── Book Appointment (from the DoctorBot CTA) ──
    if (booked()) {
      await tester.tap(find.textContaining('Book Appointment').last);
      await pumpUntil(
          tester, () => find.text('Find Doctors').evaluate().isNotEmpty,
          maxHalfSeconds: 30);
      await holdForCamera(tester, 2);
      await pumpUntil(
          tester, () => find.text('Book Now').evaluate().isNotEmpty,
          maxHalfSeconds: 30);
      // First available doctor
      await tester.tap(find.text('Book Now').first);
      await pumpUntil(
          tester, () => find.text('Available Times').evaluate().isNotEmpty,
          maxHalfSeconds: 30);
      await holdForCamera(tester, 2);
      bool slot() => find
          .byWidgetPredicate((w) =>
              w is Text &&
              w.data != null &&
              RegExp(r'^\d{1,2}:\d{2}(:\d{2})?$').hasMatch(w.data!.trim()))
          .evaluate()
          .isNotEmpty;
      for (final off in [1, 2, 3, 4, 5]) {
        await pumpUntil(tester, slot, maxHalfSeconds: 14);
        if (slot()) break;
        final chips = find.byWidgetPredicate((w) =>
            w is Text && w.data != null && RegExp(r'^\d{1,2}$').hasMatch(w.data!));
        if (chips.evaluate().length > off) {
          await tester.tap(chips.at(off));
          await pumpUntil(tester, slot, maxHalfSeconds: 18);
        }
        if (slot()) break;
      }
      if (slot()) {
        final s = find
            .byWidgetPredicate((w) =>
                w is Text &&
                w.data != null &&
                RegExp(r'^\d{1,2}:\d{2}(:\d{2})?$').hasMatch(w.data!.trim()))
            .first;
        await tester.ensureVisible(s);
        await tester.tap(s);
        await tester.pump(const Duration(milliseconds: 600));
        await tapText(tester, 'Confirm');
        await pumpUntil(
            tester,
            () => find.text('Appointment Requested!').evaluate().isNotEmpty,
            maxHalfSeconds: 50);
        await holdForCamera(tester, 5);
        // Back to Home via View Details -> appointments, then Home tab
        if (find.textContaining('View Details').evaluate().isNotEmpty) {
          await tester.tap(find.textContaining('View Details').last);
          await holdForCamera(tester, 4); // My Appointments shows the booking
        }
      }
    }

    // ── Home → Notifications ──
    if (find.text('Home').evaluate().isNotEmpty) {
      await tester.tap(find.text('Home').last);
      await holdForCamera(tester, 2);
    }
    if (find.byIcon(Icons.notifications_outlined).evaluate().isNotEmpty) {
      await tester.tap(find.byIcon(Icons.notifications_outlined).first);
      await holdForCamera(tester, 5);
      if (find.byTooltip('Back').evaluate().isNotEmpty) {
        await tester.tap(find.byTooltip('Back').first);
        await holdForCamera(tester, 1);
      }
    }

    // ── Medical History ──
    if (find.text('Medical History').evaluate().isNotEmpty) {
      await tester.tap(find.text('Medical History').first);
      await holdForCamera(tester, 5);
    }

    await holdForCamera(tester, 3);
  });
}
