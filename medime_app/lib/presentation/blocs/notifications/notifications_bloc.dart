import '../../../core/utils/error_parser.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/models/notification_dto.dart';
import '../../../data/repositories/auth_repository.dart';

abstract class NotificationsEvent {}
class LoadNotifications extends NotificationsEvent {}
class MarkNotificationRead extends NotificationsEvent {
  final String id;
  MarkNotificationRead(this.id);
}
class MarkAllNotificationsRead extends NotificationsEvent {}

abstract class NotificationsState {}
class NotificationsInitial extends NotificationsState {}
class NotificationsLoading extends NotificationsState {}
class NotificationsLoaded extends NotificationsState {
  final List<NotificationDto> notifications;
  final int unreadCount;
  NotificationsLoaded(this.notifications, this.unreadCount);
}
class NotificationsError extends NotificationsState {
  final String message;
  NotificationsError(this.message);
}

class NotificationsBloc extends Bloc<NotificationsEvent, NotificationsState> {
  final NotificationRepository _repo;

  NotificationsBloc(this._repo) : super(NotificationsInitial()) {
    on<LoadNotifications>(_onLoad);
    on<MarkNotificationRead>(_onMarkRead);
    on<MarkAllNotificationsRead>(_onMarkAllRead);
  }

  Future<void> _onLoad(LoadNotifications e, Emitter<NotificationsState> emit) async {
    emit(NotificationsLoading());
    try {
      final results = await Future.wait([
        _repo.getNotifications(),
        _repo.getUnreadCount(),
      ]);
      emit(NotificationsLoaded(
        results[0] as List<NotificationDto>,
        results[1] as int,
      ));
    } catch (e) {
      emit(NotificationsError(parseApiError(e)));
    }
  }

  Future<void> _onMarkRead(MarkNotificationRead e, Emitter<NotificationsState> emit) async {
    try {
      await _repo.markAsRead(e.id);
      add(LoadNotifications());
    } catch (e) {
      emit(NotificationsError(parseApiError(e)));
    }
  }

  Future<void> _onMarkAllRead(MarkAllNotificationsRead e, Emitter<NotificationsState> emit) async {
    try {
      await _repo.markAllRead();
      add(LoadNotifications());
    } catch (e) {
      emit(NotificationsError(parseApiError(e)));
    }
  }
}
