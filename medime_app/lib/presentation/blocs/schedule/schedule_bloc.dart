import '../../../core/utils/error_parser.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/models/schedule_item_dto.dart';
import '../../../data/repositories/auth_repository.dart';

// ── Events ────────────────────────────────────────────────────────────────────
abstract class ScheduleEvent {}

class LoadSchedule extends ScheduleEvent {
  final DateTime? date;
  LoadSchedule({this.date});
}

class ToggleScheduleItem extends ScheduleEvent {
  final String id;
  ToggleScheduleItem(this.id);
}

// ── States ────────────────────────────────────────────────────────────────────
abstract class ScheduleState {}

class ScheduleInitial extends ScheduleState {}

class ScheduleLoading extends ScheduleState {}

class ScheduleLoaded extends ScheduleState {
  final List<ScheduleItemDto> items;
  ScheduleLoaded(this.items);
}

class ScheduleError extends ScheduleState {
  final String message;
  ScheduleError(this.message);
}

// ── BLoC ──────────────────────────────────────────────────────────────────────
class ScheduleBloc extends Bloc<ScheduleEvent, ScheduleState> {
  final ScheduleRepository _repo;

  ScheduleBloc(this._repo) : super(ScheduleInitial()) {
    on<LoadSchedule>(_onLoad);
    on<ToggleScheduleItem>(_onToggle);
  }

  Future<void> _onLoad(LoadSchedule event, Emitter<ScheduleState> emit) async {
    emit(ScheduleLoading());
    try {
      final items = await _repo.getSchedule(
        date: event.date,
        onCache: (cached) {
          if (!emit.isDone) emit(ScheduleLoaded(cached));
        },
      );
      emit(ScheduleLoaded(items));
    } catch (e) {
      if (state is! ScheduleLoaded) emit(ScheduleError(parseApiError(e)));
    }
  }

  Future<void> _onToggle(ToggleScheduleItem event, Emitter<ScheduleState> emit) async {
    try {
      await _repo.toggleItem(event.id);
      add(LoadSchedule());
    } catch (e) {
      emit(ScheduleError(parseApiError(e)));
    }
  }
}
