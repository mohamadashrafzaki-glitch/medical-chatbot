import '../../../core/utils/error_parser.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/models/medication_dto.dart';

// ── Events ────────────────────────────────────────────────────────────────────
abstract class PharmacyEvent {}

class LoadRefillableMedications extends PharmacyEvent {}

// ── States ────────────────────────────────────────────────────────────────────
abstract class PharmacyState {}

class PharmacyInitial extends PharmacyState {}

class PharmacyLoading extends PharmacyState {}

class PharmacyLoaded extends PharmacyState {
  final List<MedicationDto> medications;
  PharmacyLoaded(this.medications);
}

class PharmacyError extends PharmacyState {
  final String message;
  PharmacyError(this.message);
}

// ── BLoC ──────────────────────────────────────────────────────────────────────
class PharmacyBloc extends Bloc<PharmacyEvent, PharmacyState> {
  final MedicationRepository _repo;

  PharmacyBloc(this._repo) : super(PharmacyInitial()) {
    on<LoadRefillableMedications>(_onLoad);
  }

  Future<void> _onLoad(
      LoadRefillableMedications event, Emitter<PharmacyState> emit) async {
    emit(PharmacyLoading());
    try {
      final all = await _repo.getMedications();
      final refillable = all
          .where((m) => m.stockDoses != null && m.stockDoses! <= 10)
          .toList();
      emit(PharmacyLoaded(refillable));
    } catch (e) {
      emit(PharmacyError(parseApiError(e)));
    }
  }
}
