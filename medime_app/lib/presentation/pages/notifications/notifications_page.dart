import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/notification_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/notifications/notifications_bloc.dart';
import '../../widgets/widgets.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NotificationsBloc(GetIt.I<NotificationRepository>())..add(LoadNotifications()),
      child: const _NotificationsView(),
    );
  }
}

class _NotificationsView extends StatelessWidget {
  const _NotificationsView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: BlocBuilder<NotificationsBloc, NotificationsState>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: () async {
              context.read<NotificationsBloc>().add(LoadNotifications());
              await context.read<NotificationsBloc>().stream
                  .firstWhere((s) => s is! NotificationsLoading);
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
              SliverToBoxAdapter(
                child: _NotificationsHeader(
                  unreadCount: state is NotificationsLoaded ? state.unreadCount : 0,
                  onMarkAll: state is NotificationsLoaded && state.unreadCount > 0
                      ? () => context.read<NotificationsBloc>().add(MarkAllNotificationsRead())
                      : null,
                ),
              ),
              if (state is NotificationsLoading)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state is NotificationsError)
                SliverFillRemaining(
                  child: AppErrorView(message: state.message),
                )
              else if (state is NotificationsLoaded && state.notifications.isEmpty)
                SliverFillRemaining(
                  child: Center(
                    child: Text(l10n.t('noNotifications'), style: const TextStyle(color: AppColors.textLight3)),
                  ),
                )
              else if (state is NotificationsLoaded)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (ctx, i) {
                        final n = state.notifications[i];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _NotificationCard(
                            notification: n,
                            onTap: () {
                              ctx.read<NotificationsBloc>().add(MarkNotificationRead(n.id ?? ''));
                              _navigateForNotification(ctx, n);
                            },
                          ),
                        );
                      },
                      childCount: state.notifications.length,
                    ),
                  ),
                ),
            ],
            ),
          );
        },
      ),
    );
  }
}

class _NotificationsHeader extends StatelessWidget {
  final int unreadCount;
  final VoidCallback? onMarkAll;

  const _NotificationsHeader({required this.unreadCount, this.onMarkAll});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
      padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 16, 20, 20),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Icon(Icons.arrow_back, color: Colors.white, size: 24),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.t('notificationsTitle'),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                if (unreadCount > 0)
                  Text(
                    '$unreadCount ${l10n.t('unread')}',
                    style: const TextStyle(fontSize: 13, color: Colors.white70),
                  ),
              ],
            ),
          ),
          if (onMarkAll != null)
            GestureDetector(
              onTap: onMarkAll,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  l10n.t('markAllRead'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

void _navigateForNotification(BuildContext context, NotificationDto n) {
  switch (n.type) {
    case 'lab_result':
    case 'referral':
      context.push('/lab-results');
      break;
    case 'appointment':
      context.push('/appointments');
      break;
    case 'medication':
      context.push('/medications');
      break;
    default:
      // generic — no navigation, mark-read is sufficient
      break;
  }
}

class _NotificationCard extends StatelessWidget {
  final NotificationDto notification;
  final VoidCallback onTap;

  const _NotificationCard({required this.notification, required this.onTap});

  String get _emoji {
    switch (notification.type) {
      case 'lab_result': return '🧪';
      case 'medication': return '💊';
      case 'appointment': return '📅';
      case 'referral': return '🔬';
      default: return '🔔';
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isUnread = notification.isRead == false;

    return GestureDetector(
      onTap: onTap,
      child: AppCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42, height: 42,
              decoration: BoxDecoration(
                color: isUnread
                    ? AppColors.primary.withOpacity(0.12)
                    : AppColors.bgLight,
                borderRadius: BorderRadius.circular(21),
              ),
              child: Center(child: Text(_emoji, style: const TextStyle(fontSize: 20))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          notification.title ?? l10n.t('notifications'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: isUnread ? FontWeight.w700 : FontWeight.w600,
                            color: AppColors.textLight1,
                          ),
                        ),
                      ),
                      if (isUnread)
                        Container(
                          width: 8, height: 8,
                          decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    notification.message ?? '',
                    style: const TextStyle(fontSize: 13, color: AppColors.textLight2, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
