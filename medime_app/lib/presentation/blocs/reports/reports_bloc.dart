import '../../../core/utils/error_parser.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/models/report_dto.dart';
import '../../../data/repositories/auth_repository.dart';

abstract class ReportsEvent {}
class LoadReports extends ReportsEvent {}

abstract class ReportsState {}
class ReportsInitial extends ReportsState {}
class ReportsLoading extends ReportsState {}
class ReportsLoaded extends ReportsState {
  final List<ReportDto> reports;
  ReportsLoaded(this.reports);
}
class ReportsError extends ReportsState {
  final String message;
  ReportsError(this.message);
}

class ReportsBloc extends Bloc<ReportsEvent, ReportsState> {
  final ReportRepository _repo;

  ReportsBloc(this._repo) : super(ReportsInitial()) {
    on<LoadReports>(_onLoad);
  }

  Future<void> _onLoad(LoadReports e, Emitter<ReportsState> emit) async {
    emit(ReportsLoading());
    try {
      final reports = await _repo.getReports(
        onCache: (cached) {
          if (!emit.isDone) emit(ReportsLoaded(cached));
        },
      );
      emit(ReportsLoaded(reports));
    } catch (e) {
      if (state is! ReportsLoaded) emit(ReportsError(parseApiError(e)));
    }
  }
}
