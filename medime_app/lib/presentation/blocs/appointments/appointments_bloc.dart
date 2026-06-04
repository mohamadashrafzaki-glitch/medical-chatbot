import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/models/appointment_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import 'package:medime_app/core/utils/error_parser.dart';

// ── Events ────────────────────────────────────────────────────────────────────
abstract class AppointmentsEvent {}

class LoadAppointments extends AppointmentsEvent {}

class CancelAppointment extends AppointmentsEvent {
  final String appointmentId;
  CancelAppointment(this.appointmentId);
}

// ── States ────────────────────────────────────────────────────────────────────
abstract class AppointmentsState {}

class AppointmentsInitial extends AppointmentsState {}

class AppointmentsLoading extends AppointmentsState {}

class AppointmentsLoaded extends AppointmentsState {
  final List<AppointmentDto> upcoming;
  final List<AppointmentDto> past;
  AppointmentsLoaded({required this.upcoming, required this.past});
}

class AppointmentsError extends AppointmentsState {
  final String message;
  AppointmentsError(this.message);
}

// ── BLoC ──────────────────────────────────────────────────────────────────────
class AppointmentsBloc extends Bloc<AppointmentsEvent, AppointmentsState> {
  final UserRepository _repo;

  AppointmentsBloc(this._repo) : super(AppointmentsInitial()) {
    on<LoadAppointments>(_onLoad);
    on<CancelAppointment>(_onCancel);
  }

  Future<void> _onLoad(LoadAppointments event, Emitter<AppointmentsState> emit) async {
    emit(AppointmentsLoading());
    try {
      final all = await _repo.getAppointments();
      const upcomingStatuses = {'pending', 'confirmed'};
      const pastStatuses = {'completed', 'cancelled', 'no_show'};

      final upcoming = all
          .where((a) => upcomingStatuses.contains(a.status))
          .toList();
      final past = all
          .where((a) => pastStatuses.contains(a.status))
          .toList();

      emit(AppointmentsLoaded(upcoming: upcoming, past: past));
    } catch (e) {
      emit(AppointmentsError(parseApiError(e)));
    }
  }

  Future<void> _onCancel(CancelAppointment event, Emitter<AppointmentsState> emit) async {
    emit(AppointmentsLoading());
    try {
      await _repo.cancelAppointment(event.appointmentId);
      add(LoadAppointments());
    } catch (e) {
      emit(AppointmentsError(parseApiError(e)));
    }
  }
}
