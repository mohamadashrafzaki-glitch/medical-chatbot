import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:medime_app/main.dart' as app;
import 'tc_helpers.dart';

/// Segment 03b — patient signs out, then signs back in with visible typing.
///
/// Logs in as alice.johnson, opens Profile, taps Log Out → confirms in the
/// dialog → lands on the login screen, then re-enters email + password one
/// character at a time and signs back in to Home.
///
/// MUST be launched with:
///   --dart-define=SKIP_FCM=true --dart-define=INTEGRATION_TEST=true

const _email = 'alice.johnson@medime-test.com';
const _password = 'password123';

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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('seg03b sign out then sign back in', (tester) async {
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      // ignore: avoid_print
      print('NONFATAL_ASYNC_ERROR >>> $error');
      return true;
    };

    try {
      await const FlutterSecureStorage().deleteAll();
    } catch (_) {/* first run / no store yet */}

    app.main();

    // ── Login → Home ──
    await loginAsPatient(tester, _email, _password);

    // ── Open Profile tab ──
    await pumpUntil(tester, () => find.text('Profile').evaluate().isNotEmpty,
        maxHalfSeconds: 20);
    await tester.tap(find.text('Profile').last);
    await pumpUntil(tester, () => find.text('Log Out').evaluate().isNotEmpty,
        maxHalfSeconds: 20);
    await holdForCamera(tester, 2);

    // ── Tap Log Out row → confirm in the dialog ──
    await tester.tap(find.text('Log Out').first);
    await pumpUntil(
        tester,
        () => find.textContaining('sure you want to log out').evaluate().isNotEmpty,
        maxHalfSeconds: 12);
    await holdForCamera(tester, 2);
    // The dialog's destructive confirm is the second "Log Out" label.
    await tester.tap(find.text('Log Out').last);

    // ── Back on the login screen ──
    await pumpUntil(
        tester,
        () =>
            find.text('Sign In').evaluate().isNotEmpty &&
            find.byType(TextField).evaluate().length >= 2,
        maxHalfSeconds: 30);
    await holdForCamera(tester, 2);

    // ── Sign back in with visible per-keystroke typing ──
    final fields = find.byType(TextField);
    await typeSlowly(tester, fields.first, _email);
    await typeSlowly(tester, fields.last, _password);
    await holdForCamera(tester, 1);
    await tester.tap(find.text('Sign In').last);

    // ── Home again ──
    await pumpUntil(
        tester, () => find.text('Medical History').evaluate().isNotEmpty,
        maxHalfSeconds: 50);
    expect(find.text('Medical History'), findsOneWidget,
        reason: 'Home must render after signing back in');
    await holdForCamera(tester, 4);
  });
}
