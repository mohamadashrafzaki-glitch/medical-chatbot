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

  // Last day the user is viewing. Kept so a toggle reload re-fetches the SAME
  // day instead of falling back to the server's "today" (which would snap the
  // list to a different date and drop the day the user was looking at).
  DateTime? _lastDate;

  ScheduleBloc(this._repo) : super(ScheduleInitial()) {
    on<LoadSchedule>(_onLoad);
    on<ToggleScheduleItem>(_onToggle);
  }

  Future<void> _onLoad(LoadSchedule event, Emitter<ScheduleState> emit) async {
    _lastDate = event.date ?? _lastDate;
    emit(ScheduleLoading());
    try {
      final items = await _repo.getSchedule(
        date: _lastDate,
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
      // Reload the SAME day the user is viewing (preserved in _lastDate),
      // not the server's "today".
      add(LoadSchedule(date: _lastDate));
    } catch (e) {
      emit(ScheduleError(parseApiError(e)));
    }
  }
}
