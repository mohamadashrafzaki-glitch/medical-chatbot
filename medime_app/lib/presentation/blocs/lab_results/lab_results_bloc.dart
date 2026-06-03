import '../../../core/utils/error_parser.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/models/report_dto.dart';
import '../../../data/repositories/auth_repository.dart';

// ── Events ────────────────────────────────────────────────────────────────────
abstract class LabEvent {}

class LoadLabResults extends LabEvent {}

// ── States ────────────────────────────────────────────────────────────────────
abstract class LabState {}

class LabInitial extends LabState {}

class LabLoading extends LabState {}

class LabLoaded extends LabState {
  final List<ReportDto> results;
  LabLoaded(this.results);
}

class LabError extends LabState {
  final String message;
  LabError(this.message);
}

// ── BLoC ──────────────────────────────────────────────────────────────────────
class LabResultsBloc extends Bloc<LabEvent, LabState> {
  final ReportRepository _repo;

  LabResultsBloc(this._repo) : super(LabInitial()) {
    on<LoadLabResults>(_onLoad);
  }

  Future<void> _onLoad(LoadLabResults event, Emitter<LabState> emit) async {
    emit(LabLoading());
    try {
      final results = await _repo.getReports();
      emit(LabLoaded(results));
    } catch (e) {
      emit(LabError(parseApiError(e)));
    }
  }
}
