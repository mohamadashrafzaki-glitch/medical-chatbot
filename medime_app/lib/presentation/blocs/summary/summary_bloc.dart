import '../../../core/utils/error_parser.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/models/chat_summary_dto.dart';
import '../../../data/repositories/auth_repository.dart';

abstract class SummaryEvent {}
class LoadSummaries extends SummaryEvent {}
class DeleteSummary extends SummaryEvent {
  final String id;
  DeleteSummary(this.id);
}

abstract class SummaryState {}
class SummaryInitial extends SummaryState {}
class SummaryLoading extends SummaryState {}
class SummaryLoaded extends SummaryState {
  final List<ChatSummaryDto> summaries;
  SummaryLoaded(this.summaries);
}
class SummaryError extends SummaryState {
  final String message;
  SummaryError(this.message);
}

class SummaryBloc extends Bloc<SummaryEvent, SummaryState> {
  final ChatRepository _repo;

  SummaryBloc(this._repo) : super(SummaryInitial()) {
    on<LoadSummaries>(_onLoad);
    on<DeleteSummary>(_onDelete);
  }

  Future<void> _onDelete(DeleteSummary e, Emitter<SummaryState> emit) async {
    final current = state;
    if (current is! SummaryLoaded) return;
    try {
      await _repo.deleteSummary(e.id);
      emit(SummaryLoaded(
        current.summaries.where((s) => s.id != e.id).toList(),
      ));
    } catch (err) {
      emit(SummaryError(parseApiError(err)));
    }
  }

  Future<void> _onLoad(LoadSummaries e, Emitter<SummaryState> emit) async {
    emit(SummaryLoading());
    try {
      final summaries = await _repo.getSummaries();
      emit(SummaryLoaded(summaries));
    } catch (e) {
      emit(SummaryError(parseApiError(e)));
    }
  }
}
