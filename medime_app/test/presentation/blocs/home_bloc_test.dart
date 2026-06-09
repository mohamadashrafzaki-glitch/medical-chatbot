import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:medime_app/data/models/appointment_dto.dart';
import 'package:medime_app/data/models/medication_dto.dart';
import 'package:medime_app/data/repositories/auth_repository.dart';
import 'package:medime_app/presentation/blocs/home/home_bloc.dart';

// Minimal fakes: HomeBloc only calls getAppointments / getMedications.
class _FakeUserRepo implements UserRepository {
  List<AppointmentDto> appointments;
  _FakeUserRepo(this.appointments);

  @override
  Future<List<AppointmentDto>> getAppointments({
    String? status,
    String? from,
    String? to,
    bool? upcoming,
    int? limit,
  }) async =>
      appointments;

  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeMedRepo implements MedicationRepository {
  @override
  Future<List<MedicationDto>> getMedications(
          {void Function(List<MedicationDto>)? onCache}) async =>
      const [];

  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

// Date-only ISO string offset from today by [days].
String _isoDate(int days) {
  final d = DateTime.now().add(Duration(days: days));
  return '${DateFormat('yyyy-MM-dd').format(d)}T00:00:00.000Z';
}

AppointmentDto _apt(String id, String date, {String time = '09:00'}) =>
    AppointmentDto(id: id, appointmentDate: date, startTime: time);

Future<HomeLoaded> _loadOnce(_FakeUserRepo userRepo) async {
  final bloc = HomeBloc(userRepo, _FakeMedRepo());
  final states = <HomeState>[];
  final sub = bloc.stream.listen(states.add);
  bloc.add(LoadHome());
  await Future.delayed(const Duration(milliseconds: 50));
  await sub.cancel();
  await bloc.close();
  return states.whereType<HomeLoaded>().last;
}

void main() {
  group('HomeBloc._build — next appointment selection', () {
    test('excludes past appointment and picks nearest future one', () async {
      final repo = _FakeUserRepo([
        _apt('past', _isoDate(-3)), // 3 days ago — must be excluded
        _apt('far', _isoDate(10)),
        _apt('near', _isoDate(2)), // nearest future — should win
      ]);

      final loaded = await _loadOnce(repo);

      expect(loaded.nextAppointment, isNotNull);
      expect(loaded.nextAppointment!.id, 'near');
    });

    test('keeps today as upcoming (not strictly before today)', () async {
      final repo = _FakeUserRepo([
        _apt('yesterday', _isoDate(-1)),
        _apt('today', _isoDate(0)),
      ]);

      final loaded = await _loadOnce(repo);

      expect(loaded.nextAppointment!.id, 'today');
    });

    test('returns null when every appointment is in the past', () async {
      final repo = _FakeUserRepo([
        _apt('p1', _isoDate(-5)),
        _apt('p2', _isoDate(-1)),
      ]);

      final loaded = await _loadOnce(repo);

      expect(loaded.nextAppointment, isNull);
    });

    test('keeps rows with unparseable dates rather than dropping them',
        () async {
      final repo = _FakeUserRepo([
        _apt('garbage', 'not-a-date'),
      ]);

      final loaded = await _loadOnce(repo);

      expect(loaded.nextAppointment, isNotNull);
      expect(loaded.nextAppointment!.id, 'garbage');
    });
  });
}
