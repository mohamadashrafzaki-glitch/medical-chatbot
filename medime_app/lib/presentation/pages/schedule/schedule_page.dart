import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/schedule_item_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/schedule/schedule_bloc.dart';
import '../../widgets/widgets.dart';

class SchedulePage extends StatelessWidget {
  const SchedulePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ScheduleBloc(GetIt.I<ScheduleRepository>())..add(LoadSchedule()),
      child: const _ScheduleView(),
    );
  }
}

class _ScheduleView extends StatefulWidget {
  const _ScheduleView();

  @override
  State<_ScheduleView> createState() => _ScheduleViewState();
}

class _ScheduleViewState extends State<_ScheduleView> {
  int _selectedDay = 1;

  List<_DayData> _buildDays() {
    final now = DateTime.now();
    // Show 6 days starting from Sunday of this week
    final weekday = now.weekday % 7; // 0=Sun
    final sunday = now.subtract(Duration(days: weekday));
    const labels = ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI'];
    return List.generate(6, (i) {
      final day = sunday.add(Duration(days: i));
      return _DayData(label: labels[i], number: '${day.day}');
    });
  }

  @override
  Widget build(BuildContext context) {
    final days = _buildDays();

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: GradientHeader(title: 'My Schedule', bottomPadding: 20),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 0, 0),
                  child: SizedBox(
                    height: 68,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: days.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, i) {
                        final day = days[i];
                        final selected = _selectedDay == i;
                        final faded = i == 0;
                        return GestureDetector(
                          onTap: () {
                            setState(() => _selectedDay = i);
                            context.read<ScheduleBloc>().add(LoadSchedule());
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 52,
                            decoration: BoxDecoration(
                              gradient: selected ? AppColors.gradientPrimary : null,
                              color: selected ? null : AppColors.surfaceLight,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected ? Colors.transparent : AppColors.borderLight,
                              ),
                              boxShadow: selected
                                  ? [BoxShadow(color: AppColors.teal.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))]
                                  : [],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  day.label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: selected ? Colors.white : (faded ? AppColors.textLight3 : AppColors.textLight2),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  day.number,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: selected ? Colors.white : (faded ? AppColors.textLight3 : AppColors.textLight1),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                sliver: BlocBuilder<ScheduleBloc, ScheduleState>(
                  builder: (context, state) {
                    if (state is ScheduleLoading || state is ScheduleInitial) {
                      return const SliverToBoxAdapter(
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                      );
                    }
                    if (state is ScheduleError) {
                      return SliverToBoxAdapter(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  state.message,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: AppColors.danger, fontSize: 14),
                                ),
                                const SizedBox(height: 16),
                                GradientButton(
                                  label: 'Retry',
                                  onTap: () => context.read<ScheduleBloc>().add(LoadSchedule()),
                                  margin: EdgeInsets.zero,
                                  height: 44,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }
                    if (state is ScheduleLoaded) {
                      if (state.items.isEmpty) {
                        return const SliverToBoxAdapter(
                          child: Center(
                            child: Padding(
                              padding: EdgeInsets.all(32),
                              child: Text(
                                'No items scheduled for this day.',
                                style: TextStyle(fontSize: 15, color: AppColors.textLight2),
                              ),
                            ),
                          ),
                        );
                      }
                      return SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, i) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _ScheduleCard(item: state.items[i]),
                          ),
                          childCount: state.items.length,
                        ),
                      );
                    }
                    return const SliverToBoxAdapter(child: SizedBox.shrink());
                  },
                ),
              ),
            ],
          ),
          Positioned(
            bottom: 28,
            right: 22,
            child: GestureDetector(
              onTap: () => context.go('/booking'),
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  gradient: AppColors.gradientPrimary,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: AppColors.teal.withOpacity(0.35), blurRadius: 16, offset: const Offset(0, 6))],
                ),
                child: const Icon(Icons.add, color: Colors.white, size: 28),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayData {
  final String label;
  final String number;
  const _DayData({required this.label, required this.number});
}

class _ScheduleCard extends StatelessWidget {
  final ScheduleItemDto item;
  const _ScheduleCard({required this.item});

  Color _iconBgColor() {
    switch (item.itemType) {
      case 'appointment': return const Color(0xFFDCFCE7);
      case 'medication':  return const Color(0xFFDEEAFD);
      default:            return const Color(0xFFFEF3C7);
    }
  }

  Color _iconColor() {
    switch (item.itemType) {
      case 'appointment': return AppColors.success;
      case 'medication':  return AppColors.blue;
      default:            return AppColors.warn;
    }
  }

  IconData _icon() {
    switch (item.itemType) {
      case 'appointment': return Icons.calendar_today;
      case 'medication':  return Icons.medication;
      default:            return Icons.monitor_heart;
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = item.isCompleted ?? false;

    return Opacity(
      opacity: done ? 0.5 : 1.0,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderLight),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: _iconBgColor(), borderRadius: BorderRadius.circular(12)),
              child: Icon(_icon(), color: _iconColor(), size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title ?? 'Item',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textLight1,
                      decoration: done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (item.itemTime != null && item.itemTime!.isNotEmpty) item.itemTime!,
                      if (item.detail != null && item.detail!.isNotEmpty) item.detail!,
                    ].join(' · '),
                    style: const TextStyle(fontSize: 12, color: AppColors.textLight3),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: item.id != null
                  ? () => context.read<ScheduleBloc>().add(ToggleScheduleItem(item.id!))
                  : null,
              child: done
                  ? Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: AppColors.success.withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.check, color: AppColors.success, size: 16),
                    )
                  : Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.borderLight, width: 2),
                        shape: BoxShape.circle,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
