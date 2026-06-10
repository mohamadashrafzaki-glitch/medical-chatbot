import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/core/network/api_client.dart';
import 'package:medime_app/data/models/doctor_availability_dto.dart';
import 'package:medime_app/data/models/doctor_dto.dart';
import 'package:medime_app/data/repositories/auth_repository.dart';
import 'package:medime_app/presentation/blocs/booking/booking_bloc.dart';

// Never hits the network.
class _FakeApiClient extends ApiClient {
  _FakeApiClient() : super();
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
  final List<String> _specialties;
  final List<Map<String, dynamic>> _doctors;

  // Records the specialty value searchDoctors was called with.
  String? lastSearchSpecialty;
  int searchCalls = 0;

  _FakeDoctorRepository({
    List<String> specialties = const [],
    List<Map<String, dynamic>> doctors = const [],
  })  : _specialties = specialties,
        _doctors = doctors,
        super(_FakeApiClient());

  @override
  Future<List<String>> getSpecialties() async => _specialties;

  @override
  Future<List<DoctorDto>> searchDoctors(
      {String? specialty, String? city, String? country}) async {
    searchCalls++;
    lastSearchSpecialty = specialty;
    return _doctors.map(DoctorDto.fromJson).toList();
  }

  @override
  Future<DoctorDto> getDoctorDetail(String id) async => DoctorDto(id: id);

  @override
  Future<DoctorAvailabilityDto> getAvailability(String id, String date) async =>
      DoctorAvailabilityDto(date: date, slots: const ['09:00', '10:00']);
}

// UserRepository not used by LoadSpecialties; stub everything.
class _FakeUserRepository implements UserRepository {
  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

// Records the arguments rescheduleAppointment was called with.
class _RecordingUserRepository implements UserRepository {
  int rescheduleCalls = 0;
  String? lastId;
  String? lastNewDate;
  String? lastNewTime;
  String? lastNotes;

  @override
  Future<void> rescheduleAppointment({
    required String id,
    required String newDate,
    required String newTime,
    String? notes,
  }) async {
    rescheduleCalls++;
    lastId = id;
    lastNewDate = newDate;
    lastNewTime = newTime;
    lastNotes = notes;
  }

  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  group('BookingBloc LoadSpecialties preselect', () {
    test('no initialSpecialty → unfiltered search, no chip selected', () async {
      final doctorRepo = _FakeDoctorRepository(specialties: ['Cardiology']);
      final bloc = BookingBloc(doctorRepo, _FakeUserRepository());

      bloc.add(LoadSpecialties());
      final state = await bloc.stream.firstWhere((s) => s is SpecialtiesLoaded)
          as SpecialtiesLoaded;

      expect(doctorRepo.lastSearchSpecialty, isNull);
      expect(state.selectedSpecialty, isNull);
      await bloc.close();
    });

    test('initialSpecialty → search filtered + matching chip selected', () async {
      final doctorRepo =
          _FakeDoctorRepository(specialties: ['Cardiology', 'Neurology']);
      final bloc = BookingBloc(doctorRepo, _FakeUserRepository());

      bloc.add(LoadSpecialties(initialSpecialty: 'Cardiology'));
      final state = await bloc.stream.firstWhere((s) => s is SpecialtiesLoaded)
          as SpecialtiesLoaded;

      expect(doctorRepo.lastSearchSpecialty, 'Cardiology');
      expect(state.selectedSpecialty, 'Cardiology');
      await bloc.close();
    });

    test('initialSpecialty case-insensitive → resolves to canonical chip',
        () async {
      final doctorRepo = _FakeDoctorRepository(specialties: ['Cardiology']);
      final bloc = BookingBloc(doctorRepo, _FakeUserRepository());

      bloc.add(LoadSpecialties(initialSpecialty: 'cardiology'));
      final state = await bloc.stream.firstWhere((s) => s is SpecialtiesLoaded)
          as SpecialtiesLoaded;

      // searched with bot's raw value, chip resolves to known-list casing.
      expect(doctorRepo.lastSearchSpecialty, 'cardiology');
      expect(state.selectedSpecialty, 'Cardiology');
      await bloc.close();
    });
  });

  group('BookingBloc reschedule notes (BUG-RESCHED-NOTES-001b)', () {
    // Drives the bloc through availability load + slot selection so
    // SubmitBooking has a complete doctor/date/slot context.
    Future<BookingBloc> pumpToSelectedSlot(
        _RecordingUserRepository userRepo) async {
      final bloc = BookingBloc(
        _FakeDoctorRepository(),
        userRepo,
        rescheduleAppointmentId: 'appt-1',
      );
      bloc.add(LoadAvailability(doctorId: 'doc-1', date: '2026-06-15'));
      await bloc.stream.firstWhere((s) => s is AvailabilityLoaded);
      bloc.add(SelectTimeSlot('09:00'));
      await bloc.stream.firstWhere(
          (s) => s is AvailabilityLoaded && s.selectedSlot == '09:00');
      return bloc;
    }

    test('non-empty notes are forwarded to rescheduleAppointment', () async {
      final userRepo = _RecordingUserRepository();
      final bloc = await pumpToSelectedSlot(userRepo);

      bloc.add(SubmitBooking(notes: 'Bring previous MRI scans'));
      await bloc.stream.firstWhere((s) => s is BookingSuccess);

      expect(userRepo.rescheduleCalls, 1);
      expect(userRepo.lastId, 'appt-1');
      expect(userRepo.lastNewDate, '2026-06-15');
      expect(userRepo.lastNewTime, '09:00');
      expect(userRepo.lastNotes, 'Bring previous MRI scans');
      await bloc.close();
    });

    test('empty notes → null so backend keeps existing notes', () async {
      final userRepo = _RecordingUserRepository();
      final bloc = await pumpToSelectedSlot(userRepo);

      bloc.add(SubmitBooking(notes: ''));
      await bloc.stream.firstWhere((s) => s is BookingSuccess);

      expect(userRepo.rescheduleCalls, 1);
      expect(userRepo.lastNotes, isNull);
      await bloc.close();
    });
  });
}
