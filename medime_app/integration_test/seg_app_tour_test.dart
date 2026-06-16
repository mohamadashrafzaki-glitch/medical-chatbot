import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:medime_app/main.dart' as app;
import 'tc_helpers.dart';

/// Combined patient post-visit tour — covers Segments 05, 08, 09, 10, 12 in a
/// single recording (split into per-segment clips by timestamp afterward):
///   05  My Appointments (confirmed visit)
///   12  Notifications · Medical History timeline
///   08  Medical History → Lab Results
///   09  My Medications (mark a dose taken)
///   10  Refill flow
///
/// MUST be launched with:
///   --dart-define=SKIP_FCM=true --dart-define=INTEGRATION_TEST=true

Future<void> beat(String label, Future<void> Function() body) async {
  try {
    await body();
  } catch (e) {
    // ignore: avoid_print
    print('TOUR beat "$label" skipped: $e');
  }
}

Future<void> goHome(WidgetTester t) async {
  // Bottom-nav Home tab is always in the shell; pop any pushed route first.
  for (int i = 0; i < 3; i++) {
    if (find.text('Home').evaluate().isNotEmpty &&
        find.text('Book Appointment').evaluate().isNotEmpty) break;
    final back = find.byTooltip('Back');
    if (back.evaluate().isNotEmpty) {
      await t.tap(back.first);
    } else if (find.text('Home').evaluate().isNotEmpty) {
      await t.tap(find.text('Home').last);
    }
    await t.pump(const Duration(milliseconds: 700));
  }
  await pumpUntil(t, () => find.text('Book Appointment').evaluate().isNotEmpty,
      maxHalfSeconds: 10);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('patient post-visit app tour (05/08/09/10/12)', (tester) async {
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      // ignore: avoid_print
      print('NONFATAL_ASYNC_ERROR >>> $error');
      return true;
    };
    try {
      await const FlutterSecureStorage().deleteAll();
    } catch (_) {}

    app.main();
    await loginAsPatient(
        tester, 'alice.johnson@medime-test.com', 'password123');
    await holdForCamera(tester, 2);

    // ── 05 — My Appointments ──
    await beat('05 appointments', () async {
      await tester.tap(find.text('My Appointments').first);
      await pumpUntil(
          tester, () => find.textContaining('Adam').evaluate().isNotEmpty,
          maxHalfSeconds: 20);
      await holdForCamera(tester, 5);
      await goHome(tester);
    });

    // ── 12 — Notifications ──
    await beat('12 notifications', () async {
      await tester.tap(find.byIcon(Icons.notifications_outlined).first);
      await holdForCamera(tester, 6);
      await goHome(tester);
    });

    // ── 12/08 — Medical History timeline + Lab Results ──
    await beat('08 medical history', () async {
      await tester.tap(find.text('Medical History').first);
      await holdForCamera(tester, 5); // prescriptions/timeline default
      final lab = find.text('Lab Results');
      if (lab.evaluate().isNotEmpty) {
        await tester.tap(lab.first);
        await holdForCamera(tester, 5);
      }
      await goHome(tester);
    });

    // ── 09 — My Medications (mark a dose taken) ──
    await beat('09 medications', () async {
      await tester.tap(find.text('Meds').last);
      await pumpUntil(
          tester, () => find.textContaining('Amlodipine').evaluate().isNotEmpty,
          maxHalfSeconds: 20);
      await holdForCamera(tester, 4);
      // Toggle the first medication's "taken" circle (trailing GestureDetector
      // in the med card row). Tap the unchecked circle border.
      final toggles = find.byWidgetPredicate((w) =>
          w is Container &&
          w.constraints?.maxWidth == 28 &&
          w.constraints?.maxHeight == 28);
      if (toggles.evaluate().isNotEmpty) {
        await tester.tap(toggles.first);
        await holdForCamera(tester, 4); // check fills green
      }
    });

    // ── 10 — Refill ──
    await beat('10 refill', () async {
      final refill = find.text('Refill');
      if (refill.evaluate().isNotEmpty) {
        await tester.tap(refill.first);
        await holdForCamera(tester, 6);
      }
    });

    await holdForCamera(tester, 3);
  });
}
