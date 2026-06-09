import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/error_parser.dart';
import '../../../data/models/medication_dto.dart';
import '../../../data/repositories/auth_repository.dart';

// ── Events ────────────────────────────────────────────────────────────────────
abstract class MedsEvent {}

class LoadMedications extends MedsEvent {}

class ToggleMedicationTaken extends MedsEvent {
  final String id;
  ToggleMedicationTaken(this.id);
}

class DeleteMedication extends MedsEvent {
  final String id;
  DeleteMedication(this.id);
}

class AddMedication extends MedsEvent {
  final Map<String, dynamic> data;
  AddMedication(this.data);
}

// ── States ────────────────────────────────────────────────────────────────────
abstract class MedsState {}

class MedsInitial extends MedsState {}

class MedsLoading extends MedsState {}

class MedsLoaded extends MedsState {
  final List<MedicationDto> meds;
  MedsLoaded(this.meds);
}

class MedsError extends MedsState {
  final String message;
  MedsError(this.message);
}

// ── BLoC ──────────────────────────────────────────────────────────────────────
class MedicationsBloc extends Bloc<MedsEvent, MedsState> {
  final MedicationRepository _repo;

  MedicationsBloc(this._repo) : super(MedsInitial()) {
    on<LoadMedications>(_onLoad);
    on<ToggleMedicationTaken>(_onToggle);
    on<DeleteMedication>(_onDelete);
    on<AddMedication>(_onAdd);
  }

  Future<void> _onLoad(LoadMedications event, Emitter<MedsState> emit) async {
    emit(MedsLoading());
    try {
      final meds = await _repo.getMedications(
        // Cache hit replaces the spinner instantly; fresh list follows.
        onCache: (cached) {
          if (!emit.isDone) emit(MedsLoaded(cached));
        },
      );
      emit(MedsLoaded(meds));
    } catch (e) {
      // Keep cached data on screen if it was already painted.
      if (state is! MedsLoaded) emit(MedsError(parseApiError(e)));
    }
  }

  Future<void> _onToggle(ToggleMedicationTaken event, Emitter<MedsState> emit) async {
    try {
      await _repo.toggleTaken(event.id);
      add(LoadMedications());
    } catch (e) {
      emit(MedsError(parseApiError(e)));
    }
  }

  Future<void> _onDelete(DeleteMedication event, Emitter<MedsState> emit) async {
    try {
      await _repo.deleteMedication(event.id);
      add(LoadMedications());
    } catch (e) {
      emit(MedsError(parseApiError(e)));
    }
  }

  Future<void> _onAdd(AddMedication event, Emitter<MedsState> emit) async {
    try {
      await _repo.addMedication(event.data);
      add(LoadMedications());
    } catch (e) {
      emit(MedsError(parseApiError(e)));
    }
  }
}
