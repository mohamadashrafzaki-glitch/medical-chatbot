import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/repositories/auth_repository.dart';
import 'package:medime_app/core/utils/error_parser.dart';

// ── Events ────────────────────────────────────────────────────────────────────
abstract class MedHistoryEvent {}

class LoadMedicalHistory extends MedHistoryEvent {}

// ── States ────────────────────────────────────────────────────────────────────
abstract class MedHistoryState {}

class MedHistoryInitial extends MedHistoryState {}

class MedHistoryLoading extends MedHistoryState {}

class MedHistoryLoaded extends MedHistoryState {
  final MedicalHistoryBundle bundle;
  MedHistoryLoaded(this.bundle);
}

class MedHistoryError extends MedHistoryState {
  final String message;
  MedHistoryError(this.message);
}

// ── BLoC ──────────────────────────────────────────────────────────────────────
class MedHistoryBloc extends Bloc<MedHistoryEvent, MedHistoryState> {
  final UserRepository _repo;

  MedHistoryBloc(this._repo) : super(MedHistoryInitial()) {
    on<LoadMedicalHistory>(_onLoad);
  }

  Future<void> _onLoad(LoadMedicalHistory event, Emitter<MedHistoryState> emit) async {
    emit(MedHistoryLoading());
    try {
      final grouped = await _repo.getMedicalHistoryGrouped();
      // Follow-ups come from a separate endpoint; a failure there must not
      // break the rest of the timeline.
      List<Map<String, dynamic>> followups = const [];
      try {
        followups = await _repo.getFollowups();
      } catch (_) {
        followups = const [];
      }
      emit(MedHistoryLoaded(MedicalHistoryBundle(
        prescriptions: grouped.prescriptions,
        labResults: grouped.labResults,
        pendingReferrals: grouped.pendingReferrals,
        followups: followups,
      )));
    } catch (e) {
      emit(MedHistoryError(parseApiError(e)));
    }
  }
}
