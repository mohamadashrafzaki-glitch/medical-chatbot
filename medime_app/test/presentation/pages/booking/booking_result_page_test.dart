import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/presentation/pages/booking/booking_result_page.dart';

Widget _wrap(Widget child) => MaterialApp(home: child);

void main() {
  group('BookingResultPage — success', () {
    Widget _success({String confirmationId = 'abc123'}) => _wrap(BookingResultPage(
          result: BookingResultType.success,
          confirmationId: confirmationId,
          doctorName: 'Dr. Smith',
          date: '2026-06-10',
          time: '09:00',
        ));

    testWidgets('AppBar title is "Booking Confirmed"', (tester) async {
      await tester.pumpWidget(_success());
      await tester.pump();
      expect(find.text('Booking Confirmed'), findsOneWidget);
    });

    testWidgets('shows "Appointment Booked!" heading', (tester) async {
      await tester.pumpWidget(_success());
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Appointment Booked!'), findsOneWidget);
    });

    testWidgets('shows doctor name, date, time', (tester) async {
      await tester.pumpWidget(_success());
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Dr. Smith'), findsOneWidget);
      expect(find.text('2026-06-10'), findsOneWidget);
      expect(find.text('09:00'), findsOneWidget);
    });

    testWidgets('truncates confirmation ID longer than 8 chars', (tester) async {
      await tester.pumpWidget(_success(confirmationId: 'abcdefghijk'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('#ABCDEFGH'), findsOneWidget);
    });

    testWidgets('shows short confirmation ID as uppercase', (tester) async {
      await tester.pumpWidget(_success(confirmationId: 'abc'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('#ABC'), findsOneWidget);
    });

    testWidgets('shows "View My Schedule" button', (tester) async {
      await tester.pumpWidget(_success());
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('View My Schedule'), findsOneWidget);
    });

    testWidgets('shows "Back to Home" link', (tester) async {
      await tester.pumpWidget(_success());
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Back to Home'), findsOneWidget);
    });

    testWidgets('shows reminder text', (tester) async {
      await tester.pumpWidget(_success());
      await tester.pump(const Duration(milliseconds: 700));
      expect(
        find.text("You'll receive a reminder before your visit."),
        findsOneWidget,
      );
    });
  });

  group('BookingResultPage — slotConflict', () {
    const _conflict = BookingResultPage(result: BookingResultType.slotConflict);

    testWidgets('AppBar title is "Booking Failed"', (tester) async {
      await tester.pumpWidget(_wrap(_conflict));
      await tester.pumpAndSettle();
      expect(find.text('Booking Failed'), findsOneWidget);
    });

    testWidgets('shows "Slot Already Taken"', (tester) async {
      await tester.pumpWidget(_wrap(_conflict));
      await tester.pumpAndSettle();
      expect(find.text('Slot Already Taken'), findsOneWidget);
    });

    testWidgets('shows "Choose Another Time" button', (tester) async {
      await tester.pumpWidget(_wrap(_conflict));
      await tester.pumpAndSettle();
      expect(find.text('Choose Another Time'), findsOneWidget);
    });

    testWidgets('shows conflict explanation text', (tester) async {
      await tester.pumpWidget(_wrap(_conflict));
      await tester.pumpAndSettle();
      expect(
        find.text(
            'Someone just booked that time slot. Please select a different time.'),
        findsOneWidget,
      );
    });
  });

  group('BookingResultPage — error', () {
    testWidgets('AppBar title is "Booking Failed"', (tester) async {
      await tester.pumpWidget(_wrap(const BookingResultPage(
        result: BookingResultType.error,
        errorMessage: 'Network error.',
      )));
      await tester.pump();
      expect(find.text('Booking Failed'), findsAtLeastNWidgets(1));
    });

    testWidgets('shows custom error message', (tester) async {
      await tester.pumpWidget(_wrap(const BookingResultPage(
        result: BookingResultType.error,
        errorMessage: 'Network error occurred.',
      )));
      await tester.pump();
      expect(find.text('Network error occurred.'), findsOneWidget);
    });

    testWidgets('shows default message when errorMessage is null', (tester) async {
      await tester.pumpWidget(_wrap(const BookingResultPage(
        result: BookingResultType.error,
      )));
      await tester.pump();
      expect(find.text('Something went wrong.'), findsOneWidget);
    });

    testWidgets('shows "Try Again" button', (tester) async {
      await tester.pumpWidget(_wrap(const BookingResultPage(
        result: BookingResultType.error,
        errorMessage: 'Failed.',
      )));
      await tester.pump();
      expect(find.text('Try Again'), findsOneWidget);
    });

    testWidgets('shows "Booking Failed" heading', (tester) async {
      await tester.pumpWidget(_wrap(const BookingResultPage(
        result: BookingResultType.error,
        errorMessage: 'Failed.',
      )));
      await tester.pump();
      // AppBar + body heading both say "Booking Failed"
      expect(find.text('Booking Failed'), findsAtLeastNWidgets(2));
    });
  });
}
