import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/repositories/auth_repository.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final _notifRepo = getIt<NotificationRepository>();
  List _notifications = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try { _notifications = await _notifRepo.getNotifications(); } catch (_) {}
    setState(() => _loading = false);
  }

  IconData _iconFor(String? name) {
    switch (name) {
      case 'alert-triangle': return Icons.warning_amber;
      case 'Check': return Icons.check_circle;
      case 'clipboard-list': return Icons.assignment;
      case 'Pill': return Icons.medication;
      case 'UserPlus': return Icons.person_add;
      default: return Icons.notifications;
    }
  }

  void _navigateFor(Map n) {
    final type    = n['type']    as String? ?? '';
    final title   = (n['title']  as String? ?? '').toLowerCase();
    final message = (n['message'] as String? ?? '').toLowerCase();
    final text = '$title $message';

    if (type == 'appointment' || text.contains('appointment')) {
      context.go('/schedule');
    } else if (type == 'medication' || text.contains('medication') || text.contains('refill') || text.contains('prescription')) {
      context.go('/medications');
    } else if (type == 'invitation' || text.contains('invited') || text.contains('family')) {
      context.go('/family');
    } else if (text.contains('lab') || text.contains('result') || text.contains('test')) {
      context.go('/lab-results');
    } else if (text.contains('pharmacy') || text.contains('order') || text.contains('shipped') || text.contains('delivered')) {
      context.go('/pharmacy-order');
    } else if (text.contains('report')) {
      context.go('/reports');
    } else {
      // default: stay on notifications page (already here)
    }
  }

  Color _colorFor(String? cls) {
    if (cls == null) return AppColors.info;
    if (cls.contains('red')) return AppColors.error;
    if (cls.contains('purple')) return AppColors.secondary;
    if (cls.contains('indigo')) return AppColors.cardIndigo;
    if (cls.contains('orange')) return AppColors.warning;
    if (cls.contains('green')) return AppColors.success;
    return AppColors.info;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications'), actions: [
        TextButton(onPressed: () async { await _notifRepo.markAllRead(); _load(); }, child: const Text('Mark all read')),
      ]),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _notifications.isEmpty
          ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.notifications_off, size: 64, color: AppColors.textLight),
              SizedBox(height: 12), Text('You are all caught up!', style: TextStyle(color: AppColors.textSecondary))]))
          : ListView.builder(padding: const EdgeInsets.all(16), itemCount: _notifications.length,
            itemBuilder: (_, i) {
              final n = _notifications[i];
              final isRead = n['is_read'] == true;
              return Dismissible(
                key: Key(n['id'].toString()),
                background: Container(
                  decoration: BoxDecoration(color: AppColors.success, borderRadius: BorderRadius.circular(12)),
                  alignment: AlignmentDirectional.centerEnd,
                  padding: const EdgeInsetsDirectional.only(end: 16),
                  child: const Icon(Icons.check, color: Colors.white),
                ),
                onDismissed: (_) async {
                  await _notifRepo.markAsRead(n['id']);
                  setState(() => _notifications.removeAt(i));
                },
                child: GestureDetector(
                  onTap: () async {
                    if (!isRead) {
                      await _notifRepo.markAsRead(n['id']);
                      setState(() => _notifications[i] = {...n, 'is_read': true});
                    }
                    _navigateFor(n);
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isRead ? Colors.white : _colorFor(n['bg_class']).withOpacity(0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isRead ? AppColors.divider.withOpacity(0.5) : _colorFor(n['color_class']).withOpacity(0.3),
                        width: isRead ? 1.0 : 1.5,
                      ),
                    ),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: _colorFor(n['color_class']).withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                        child: Icon(_iconFor(n['icon_name']), color: _colorFor(n['color_class']), size: 20)),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(n['title'] ?? '', style: TextStyle(fontWeight: isRead ? FontWeight.w400 : FontWeight.w700, fontSize: 13)),
                        const SizedBox(height: 2),
                        Text(n['message'] ?? '', style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4)),
                      ])),
                      if (!isRead)
                        Container(width: 8, height: 8, margin: const EdgeInsets.only(top: 4),
                          decoration: BoxDecoration(color: _colorFor(n['color_class']), shape: BoxShape.circle)),
                    ]),
                  ),
                ),
              );
            }),
    );
  }
}
