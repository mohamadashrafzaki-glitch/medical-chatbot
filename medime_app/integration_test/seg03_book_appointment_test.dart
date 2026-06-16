import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/intl.dart';

import 'package:medime_app/main.dart' as app;
import 'tc_helpers.dart';

/// Segment 03 — patient books an appointment with Dr. Adam Smith (live).
///
/// Drives the booking flow through Flutter's gesture system: logs in as
/// alice.johnson (MFA-free), opens the Book Appointment grid card from home,
/// picks Dr. Adam Smith, selects the first available date+time slot on the
/// slot page, types a visible note, and confirms — ending on the
/// "Appointment Requested!" result screen that hands into Segment 04 (doctor
/// confirm on the portal).
///
/// MUST be launched with:
///   --dart-define=SKIP_FCM=true --dart-define=INTEGRATION_TEST=true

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

  testWidgets('seg03 book appointment with Dr. Adam Smith', (tester) async {
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      // ignore: avoid_print
      print('NONFATAL_ASYNC_ERROR >>> $error');
      return true; // handled — keep the live test session alive.
    };

    try {
      await const FlutterSecureStorage().deleteAll();
    } catch (_) {/* first run / no store yet */}

    app.main();

    // ── Login → Home (alice.johnson — MFA-free patient) ──
    await loginAsPatient(
        tester, 'alice.johnson@medime-test.com', 'password123');

    // ── Open Book Appointment from the home action grid ──
    await pumpUntil(
        tester, () => find.text('Book Appointment').evaluate().isNotEmpty,
        maxHalfSeconds: 20);
    await tester.tap(find.text('Book Appointment').first);

    // ── Doctor list loads (SpecialtiesLoaded → Find Doctors) ──
    await pumpUntil(
        tester, () => find.text('Find Doctors').evaluate().isNotEmpty,
        maxHalfSeconds: 40);
    await holdForCamera(tester, 2); // read the doctor list

    // Wait for the doctor cards to populate (Book Now buttons render).
    await pumpUntil(
        tester, () => find.text('Book Now').evaluate().isNotEmpty,
        maxHalfSeconds: 30);

    // ── Pick Dr. Adam Smith: scroll his card into view, tap its Book Now ──
    final adamName = find.textContaining('Adam Smith');
    // ignore: avoid_print
    print('SEG03_DIAG bookNow=${find.text('Book Now').evaluate().length} '
        'scrollables=${find.byType(Scrollable).evaluate().length} '
        'adam=${adamName.evaluate().length} '
        'noDocs=${find.textContaining('No doctors').evaluate().isNotEmpty}');
    // Manual bounded scroll on the vertical doctor ListView (last Scrollable).
    for (int i = 0; i < 16 && adamName.evaluate().isEmpty; i++) {
      final scrollables = find.byType(Scrollable);
      if (scrollables.evaluate().isEmpty) {
        await tester.pump(const Duration(milliseconds: 500));
        continue;
      }
      await tester.drag(scrollables.last, const Offset(0, -280));
      await tester.pump(const Duration(milliseconds: 350));
    }
    expect(adamName, findsWidgets, reason: 'Dr. Adam Smith must be listed');
    await tester.pump(const Duration(milliseconds: 500));
    await holdForCamera(tester, 1);

    // The Book Now button is a sibling inside the same _DoctorCard Row.
    final bookNow = find
        .descendant(
          of: find.ancestor(of: adamName.first, matching: find.byType(Row)).first,
          matching: find.text('Book Now'),
        )
        .first;
    await tester.tap(bookNow);

    // ── Slot page: find a date with availability, then a time slot ──
    await pumpUntil(
        tester, () => find.text('Available Times').evaluate().isNotEmpty,
        maxHalfSeconds: 30);
    await holdForCamera(tester, 2);

    // A bookable time slot renders as a Text matching HH:MM inside the grid.
    bool slotShown() => find
        .byWidgetPredicate((w) =>
            w is Text &&
            w.data != null &&
            RegExp(r'^\d{1,2}:\d{2}(:\d{2})?$').hasMatch(w.data!.trim()))
        .evaluate()
        .isNotEmpty;

    final now = DateTime.now();
    final dates = List.generate(7, (i) => now.add(Duration(days: i)));
    // Try each upcoming day (then today last) until availability appears.
    final order = [1, 2, 3, 4, 5, 6, 0];
    for (final off in order) {
      // Wait first in case the initial (today) load already has slots.
      await pumpUntil(tester, slotShown, maxHalfSeconds: 16);
      if (slotShown()) break;
      final dayStr = DateFormat('d').format(dates[off]);
      final chip = find.text(dayStr);
      if (chip.evaluate().isEmpty) continue;
      await tester.tap(chip.first);
      await pumpUntil(tester, slotShown, maxHalfSeconds: 20);
      if (slotShown()) break;
    }
    expect(slotShown(), true,
        reason: 'Dr. Adam Smith must have at least one available slot');
    await holdForCamera(tester, 2);

    // ── Select the first available time slot ──
    final firstSlot = find
        .byWidgetPredicate((w) =>
            w is Text &&
            w.data != null &&
            RegExp(r'^\d{1,2}:\d{2}(:\d{2})?$').hasMatch(w.data!.trim()))
        .first;
    await tester.ensureVisible(firstSlot);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(firstSlot);
    await tester.pump(const Duration(milliseconds: 600));

    // ── Type a visible note (best-effort: the notes field lives at the bottom
    // of a lazy ListView and the keyboard can scroll it out of the build set,
    // so a failure here must not abort the booking recording) ──
    try {
      final notes = find.byType(TextFormField);
      if (notes.evaluate().isNotEmpty) {
        await tester.ensureVisible(notes.first);
        await tester.pump(const Duration(milliseconds: 400));
        await typeSlowly(tester, notes.first, 'Follow-up on persistent cough');
      }
    } catch (e) {
      // ignore: avoid_print
      print('SEG03 notes skipped: $e');
    }
    await holdForCamera(tester, 2);

    // ── Confirm booking ──
    final confirm = find.text('Confirm');
    await tester.ensureVisible(confirm.last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(confirm.last);

    // ── Result: "Appointment Requested!" ──
    await pumpUntil(
        tester,
        () => find.text('Appointment Requested!').evaluate().isNotEmpty,
        maxHalfSeconds: 50);
    expect(find.text('Appointment Requested!'), findsOneWidget,
        reason: 'Booking must conclude on the confirmation screen');
    await holdForCamera(tester, 6); // hold the confirmation on camera
  });
}
