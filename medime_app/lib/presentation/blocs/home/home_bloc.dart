import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/cache/cache_reader.dart';
import '../../../data/models/appointment_dto.dart';
import '../../../data/models/medication_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import 'package:medime_app/core/utils/error_parser.dart';

// ── Events ────────────────────────────────────────────────────────────────────
abstract class HomeEvent {}

class LoadHome extends HomeEvent {}

// ── States ────────────────────────────────────────────────────────────────────
abstract class HomeState {}

class HomeInitial extends HomeState {}

class HomeLoading extends HomeState {}

class HomeLoaded extends HomeState {
  final AppointmentDto? nextAppointment;
  final List<MedicationDto> pendingMeds;
  HomeLoaded({this.nextAppointment, required this.pendingMeds});
}

class HomeError extends HomeState {
  final String message;
  HomeError(this.message);
}

// ── BLoC ──────────────────────────────────────────────────────────────────────
class HomeBloc extends Bloc<HomeEvent, HomeState> {
  final UserRepository _repo;
  final MedicationRepository _medRepo;

  HomeBloc(this._repo, this._medRepo) : super(HomeInitial()) {
    on<LoadHome>(_onLoadHome);
  }

  Future<void> _onLoadHome(LoadHome event, Emitter<HomeState> emit) async {
    emit(HomeLoading());

    // Cache-then-network: paint the dashboard from cached appointments + meds
    // (if any) before the network resolves, so the home screen never blocks on
    // a spinner for a returning user.
    final cachedAppts = await CacheReader.read<List<AppointmentDto>>(
      '/appointments',
      (j) => (j as List)
          .map((e) => AppointmentDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
    final cachedMeds = await CacheReader.read<List<MedicationDto>>(
      '/medications',
      (j) => (j as List)
          .map((e) => MedicationDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
    if ((cachedAppts != null || cachedMeds != null) && !emit.isDone) {
      emit(_build(cachedAppts ?? const [], cachedMeds ?? const []));
    }

    try {
      final results = await Future.wait([
        _repo.getAppointments(status: 'confirmed'),
        _medRepo.getMedications(),
      ]);
      emit(_build(
        results[0] as List<AppointmentDto>,
        results[1] as List<MedicationDto>,
      ));
    } catch (e) {
      // Keep the cached dashboard on screen if it was already painted.
      if (state is! HomeLoaded) emit(HomeError(parseApiError(e)));
    }
  }

  // Sorts appointments chronologically and selects the next confirmed visit
  // plus up to three pending (untaken) medications. Past-dated appointments
  // (date strictly before today) are excluded so a passed visit is never shown
  // as the "next" appointment. Rows with an unparseable date are kept rather
  // than silently dropped — losing valid future data is worse than the rare
  // case of an oddly-formatted but still-upcoming row sorting first.
  HomeLoaded _build(
      List<AppointmentDto> appointments, List<MedicationDto> allMeds) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final upcoming = appointments.where((a) {
      final date = _parseDateOnly(a.appointmentDate);
      if (date == null) return true; // keep unparseable rows
      return !date.isBefore(today); // exclude dates strictly before today
    }).toList();

    final sorted = upcoming
      ..sort((a, b) {
        final cmp = (a.appointmentDate ?? '').compareTo(b.appointmentDate ?? '');
        if (cmp != 0) return cmp;
        return (a.startTime ?? '').compareTo(b.startTime ?? '');
      });
    return HomeLoaded(
      nextAppointment: sorted.isNotEmpty ? sorted.first : null,
      pendingMeds: allMeds.where((m) => m.isTaken != true).take(3).toList(),
    );
  }

  // Parses the date-only part of an appointment date string. Accepts ISO 8601
  // (`2026-06-07T00:00:00.000Z`) and bare `YYYY-MM-DD`. Returns null when the
  // value is null/empty or cannot be parsed.
  static DateTime? _parseDateOnly(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final datePart = raw.split('T').first; // strip any time component
    final parsed = DateTime.tryParse(datePart);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }
}
