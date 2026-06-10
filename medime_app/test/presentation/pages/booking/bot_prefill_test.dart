import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:medime_app/core/network/api_client.dart';
import 'package:medime_app/core/utils/bot_prefill.dart';
import 'package:medime_app/data/models/doctor_availability_dto.dart';
import 'package:medime_app/data/models/doctor_dto.dart';
import 'package:medime_app/data/repositories/auth_repository.dart';
import 'package:medime_app/presentation/pages/booking/booking_page.dart';
import 'package:medime_app/presentation/pages/booking/select_time_slot_page.dart';

// Minimal ApiClient override — never hits network.
class _FakeApiClient extends ApiClient {
  @override
  Future<Response<dynamic>> get(String path,
          {Map<String, dynamic>? queryParams}) async =>
      Response(
        requestOptions: RequestOptions(path: path),
        data: <dynamic>[],
        statusCode: 200,
      );
}

class _FakeDoctorRepository extends DoctorRepository {
  _FakeDoctorRepository() : super(_FakeApiClient());

  @override
  Future<List<String>> getSpecialties() async => ['Cardiology'];

  @override
  Future<List<DoctorDto>> searchDoctors(
          {String? specialty, String? city, String? country}) async =>
      [];

  @override
  Future<DoctorDto> getDoctorDetail(String id) async => DoctorDto.fromJson({
        'id': id,
        'first_name': 'John',
        'last_name': 'Smith',
        'specialization': 'Cardiology',
      });

  @override
  Future<DoctorAvailabilityDto> getAvailability(String id, String date) async =>
      const DoctorAvailabilityDto(slots: ['09:00']);
}

class _FakeUserRepository extends UserRepository {
  _FakeUserRepository() : super(_FakeApiClient());
}

const _summary = 'Bot triage summary: chest pain, see a cardiologist.';

Widget _slotPage({String? rescheduleId}) => MaterialApp(
      home: SelectTimeSlotPage(
        doctorId: 'doc-1',
        doctorName: 'Dr. John Smith',
        specialty: 'Cardiology',
        rescheduleAppointmentId: rescheduleId,
      ),
    );

final _getIt = GetIt.instance;

void main() {
  setUp(() async {
    await _getIt.reset();
    BotPrefill.clear();
    _getIt.registerLazySingleton<DoctorRepository>(() => _FakeDoctorRepository());
    _getIt.registerLazySingleton<UserRepository>(() => _FakeUserRepository());
  });

  tearDown(() async {
    BotPrefill.clear();
    await _getIt.reset();
  });

  group('BotPrefill (unit)', () {
    test('take returns the primed value exactly once', () {
      BotPrefill.prime(_summary);

      expect(BotPrefill.take(), _summary);
      expect(BotPrefill.take(), isNull, reason: 'second take must be empty');
    });

    test('take returns null when never primed', () {
      expect(BotPrefill.take(), isNull);
    });

    test('clear discards an unconsumed value', () {
      BotPrefill.prime(_summary);
      BotPrefill.clear();

      expect(BotPrefill.take(), isNull);
    });

    test('re-priming replaces the previous value', () {
      BotPrefill.prime('old summary');
      BotPrefill.prime(_summary);

      expect(BotPrefill.take(), _summary);
    });
  });

  group('SelectTimeSlotPage consume-once', () {
    testWidgets('seeds Notes from the bot prefill exactly once', (tester) async {
      // Arrange: bot CTA primed the holder before navigating.
      BotPrefill.prime(_summary);

      // Act: first slot page instance (bot flow).
      await tester.pumpWidget(_slotPage());
      await tester.pumpAndSettle();

      // Assert: notes field shows the editable summary.
      expect(find.widgetWithText(TextFormField, _summary), findsOneWidget);

      // Act: second instantiation of the flow (back-stack re-entry /
      // second doctor / later direct booking).
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pumpWidget(_slotPage());
      await tester.pumpAndSettle();

      // Assert: prefill was consumed — Notes field is empty.
      expect(find.text(_summary), findsNothing);
      expect(BotPrefill.take(), isNull);
    });

    testWidgets('direct booking flow (never primed) yields empty Notes',
        (tester) async {
      await tester.pumpWidget(_slotPage());
      await tester.pumpAndSettle();

      expect(find.text(_summary), findsNothing);
      final field = tester.widget<TextFormField>(find.byType(TextFormField));
      expect(field.controller?.text, isEmpty);
    });

    testWidgets('reschedule flow never shows bot notes and burns the prefill',
        (tester) async {
      BotPrefill.prime(_summary);

      await tester.pumpWidget(_slotPage(rescheduleId: 'apt-1'));
      await tester.pumpAndSettle();

      expect(find.text(_summary), findsNothing);
      expect(BotPrefill.take(), isNull,
          reason: 'a slot-page visit must always burn the pending prefill');
    });
  });

  group('BookAppointmentPage abandoned bot flow', () {
    testWidgets('disposing the booking list clears an unconsumed prefill',
        (tester) async {
      // Bot CTA primed, user lands on the booking list…
      BotPrefill.prime(_summary);
      await tester.pumpWidget(const MaterialApp(home: BookingPage()));
      await tester.pumpAndSettle();

      // …then abandons the flow without opening a slot page.
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));

      expect(BotPrefill.take(), isNull,
          reason: 'abandoned bot flow must not leak into later bookings');
    });
  });
}
