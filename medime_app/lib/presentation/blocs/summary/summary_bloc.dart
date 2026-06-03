import '../../../core/utils/error_parser.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/models/chat_summary_dto.dart';
import '../../../data/repositories/auth_repository.dart';

abstract class SummaryEvent {}
class LoadSummaries extends SummaryEvent {}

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
