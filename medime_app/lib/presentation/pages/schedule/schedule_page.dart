import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../core/utils/error_handler.dart';

class SchedulePage extends StatefulWidget {
  const SchedulePage({super.key});
  @override State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  int _selectedDay = DateTime.now().day;
  final _scheduleRepo = getIt<ScheduleRepository>();
  List _items = [];
  bool _loading = true;

  @override
  void initState() { super.initState(); _loadSchedule(); }

  Future<void> _loadSchedule() async {
    setState(() => _loading = true);
    try {
      final date = DateTime(DateTime.now().year, DateTime.now().month, _selectedDay);
      _items = await _scheduleRepo.getSchedule(date: date.toIso8601String().split('T')[0]);
    } catch (_) { _items = []; }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.t('dailySchedule')), actions: [
        IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: () => context.go('/booking')),
      ]),
      body: Column(children: [
        // Day selector
        SizedBox(height: 72, child: ListView.builder(
          scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: 31, itemBuilder: (_, i) {
            final day = i + 1;
            final isSelected = day == _selectedDay;
            return GestureDetector(
              onTap: () { setState(() => _selectedDay = day); _loadSchedule(); },
              child: Container(width: 48, margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: isSelected ? null : Border.all(color: AppColors.divider),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('$day', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700,
                    color: isSelected ? Colors.white : AppColors.textPrimary)),
                  Text(_weekday(day), style: TextStyle(fontSize: 10,
                    color: isSelected ? Colors.white.withOpacity(0.8) : AppColors.textSecondary)),
                ]),
              ),
            );
          },
        )),
        const SizedBox(height: 16),
        // Schedule list
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
            ? Center(child: Text(l.t('noActivities'), style: TextStyle(color: AppColors.textSecondary)))
            : ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _items.length,
                itemBuilder: (_, i) {
                  final isApptOnly = _items[i]['is_appointment_only'] == true;
                  return _ScheduleCard(
                    item: _items[i],
                    onToggle: isApptOnly ? null : () async {
                      try { await _scheduleRepo.toggleItem(_items[i]['id'].toString()); } catch (_) {}
                      _loadSchedule();
                    },
                  );
                },
              ),
        ),
      ]),
    );
  }

  String _weekday(int day) {
    try {
      final d = DateTime(DateTime.now().year, DateTime.now().month, day);
      final isAr = Localizations.localeOf(context).languageCode == 'ar';
      final en = ['Sun','Mon','Tue','Wed','Thu','Fri','Sat'];
      final ar = ['أحد','اثن','ثلا','أرب','خمي','جمع','سبت'];
      return (isAr ? ar : en)[d.weekday % 7];
    } catch (_) { return ''; }
  }
}

class _ScheduleCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final VoidCallback? onToggle;
  const _ScheduleCard({required this.item, required this.onToggle});

  Color _parseColor(String? cls) {
    if (cls == null) return AppColors.cyanLight;
    if (cls.contains('purple')) return AppColors.purpleLight;
    if (cls.contains('orange')) return AppColors.orangeLight;
    if (cls.contains('red')) return AppColors.redLight;
    if (cls.contains('indigo')) return AppColors.indigoLight;
    return AppColors.cyanLight;
  }

  IconData _iconFor(String? type) {
    switch (type) {
      case 'appointment': return Icons.medical_services;
      case 'test': return Icons.science;
      case 'reminder': return Icons.alarm;
      default: return Icons.medication;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCompleted = item['is_completed'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _parseColor(item['color_class']),
        borderRadius: BorderRadius.circular(16),
        border: isCompleted ? Border.all(color: AppColors.success, width: 2) : null,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.7), borderRadius: BorderRadius.circular(12)),
          child: Icon(_iconFor(item['item_type']), size: 24)),
        title: Text(item['title'] ?? '', style: TextStyle(fontWeight: FontWeight.w600,
          decoration: isCompleted ? TextDecoration.lineThrough : null)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(formatTime(item['item_time']), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          if (item['detail'] != null) Text(item['detail'], style: const TextStyle(fontSize: 11)),
        ]),
        trailing: onToggle == null
            // Appointment-only rows: show a status badge, not a toggle
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  (item['status'] ?? 'confirmed').toString().toUpperCase(),
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.primary),
                ),
              )
            : GestureDetector(
                onTap: onToggle,
                child: Container(width: 28, height: 28,
                  decoration: BoxDecoration(
                    color: isCompleted ? AppColors.success : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: isCompleted ? AppColors.success : AppColors.divider, width: 2),
                  ),
                  child: isCompleted ? const Icon(Icons.check, color: Colors.white, size: 16) : null,
                ),
              ),
      ),
    );
  }
}
