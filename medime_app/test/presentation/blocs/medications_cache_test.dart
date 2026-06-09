import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/data/models/medication_dto.dart';
import 'package:medime_app/data/repositories/auth_repository.dart';
import 'package:medime_app/presentation/blocs/medications/medications_bloc.dart';

// Fake repo that mimics the cache-then-network contract: invokes onCache with
// a cached list (when provided), then resolves with the fresh network list.
class _FakeMedRepo implements MedicationRepository {
  List<MedicationDto> cached;
  List<MedicationDto> fresh;
  Exception? networkError;

  _FakeMedRepo({this.cached = const [], this.fresh = const [], this.networkError});

  @override
  Future<List<MedicationDto>> getMedications(
      {void Function(List<MedicationDto>)? onCache}) async {
    if (onCache != null && cached.isNotEmpty) onCache(cached);
    if (networkError != null) throw networkError!;
    return fresh;
  }

  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

MedicationDto _med(String id, {bool taken = false}) =>
    MedicationDto(id: id, name: id, isTaken: taken);

void main() {
  group('MedicationsBloc — cache-then-network', () {
    test('emits cached list then fresh list', () async {
      final repo = _FakeMedRepo(
        cached: [_med('cached-1')],
        fresh: [_med('fresh-1'), _med('fresh-2')],
      );
      final bloc = MedicationsBloc(repo);

      final states = <MedsState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(LoadMedications());
      await Future.delayed(const Duration(milliseconds: 50));

      // Loading → Loaded(cached) → Loaded(fresh)
      expect(states[0], isA<MedsLoading>());
      expect((states[1] as MedsLoaded).meds.map((m) => m.id), ['cached-1']);
      expect((states[2] as MedsLoaded).meds.map((m) => m.id),
          ['fresh-1', 'fresh-2']);

      await sub.cancel();
      await bloc.close();
    });

    test('cached list stays on screen when network then fails', () async {
      final repo = _FakeMedRepo(
        cached: [_med('cached-1')],
        networkError: Exception('offline'),
      );
      final bloc = MedicationsBloc(repo);

      final states = <MedsState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(LoadMedications());
      await Future.delayed(const Duration(milliseconds: 50));

      // Loading → Loaded(cached); error is suppressed because cache is shown.
      expect(states.last, isA<MedsLoaded>());
      expect(states.whereType<MedsError>(), isEmpty);

      await sub.cancel();
      await bloc.close();
    });

    test('emits error when no cache and network fails', () async {
      final repo = _FakeMedRepo(
        cached: const [],
        networkError: Exception('offline'),
      );
      final bloc = MedicationsBloc(repo);

      final states = <MedsState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(LoadMedications());
      await Future.delayed(const Duration(milliseconds: 50));

      expect(states.last, isA<MedsError>());

      await sub.cancel();
      await bloc.close();
    });
  });
}
