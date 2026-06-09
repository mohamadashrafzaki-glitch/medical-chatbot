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
      final bundle = await _repo.getMedicalHistoryGrouped();
      emit(MedHistoryLoaded(bundle));
    } catch (e) {
      emit(MedHistoryError(parseApiError(e)));
    }
  }
}
