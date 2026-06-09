import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/core/network/api_client.dart';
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
}

// UserRepository not used by LoadSpecialties; stub everything.
class _FakeUserRepository implements UserRepository {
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
}
