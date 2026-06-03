import 'package:flutter_bloc/flutter_bloc.dart';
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
    try {
      final results = await Future.wait([
        _repo.getAppointments(status: 'confirmed'),
        _medRepo.getMedications(),
      ]);

      final appointments = results[0] as List<AppointmentDto>;
      final allMeds = results[1] as List<MedicationDto>;

      appointments.sort((a, b) {
        final dateA = a.appointmentDate ?? '';
        final dateB = b.appointmentDate ?? '';
        final cmp = dateA.compareTo(dateB);
        if (cmp != 0) return cmp;
        return (a.startTime ?? '').compareTo(b.startTime ?? '');
      });

      final nextAppointment = appointments.isNotEmpty ? appointments.first : null;
      final pendingMeds = allMeds
          .where((m) => m.isTaken != true)
          .take(3)
          .toList();

      emit(HomeLoaded(nextAppointment: nextAppointment, pendingMeds: pendingMeds));
    } catch (e) {
      emit(HomeError(parseApiError(e)));
    }
  }
}
