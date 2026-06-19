import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/appointment_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/appointments/appointments_bloc.dart';
import '../../widgets/widgets.dart';

class AppointmentsPage extends StatelessWidget {
  const AppointmentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AppointmentsBloc(GetIt.I<UserRepository>())..add(LoadAppointments()),
      child: const _AppointmentsView(),
    );
  }
}

class _AppointmentsView extends StatefulWidget {
  const _AppointmentsView();

  @override
  State<_AppointmentsView> createState() => _AppointmentsViewState();
}

class _AppointmentsViewState extends State<_AppointmentsView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openReschedule(BuildContext context, AppointmentDto apt) {
    // No doctor id (legacy row) → fall back to generic booking flow.
    if (apt.id == null || apt.doctorId == null) {
      context.push('/booking');
      return;
    }
    final doctorName = apt.doctorFirst != null
        ? 'Dr. ${apt.doctorFirst} ${apt.doctorLast ?? ''}'.trim()
        : 'Doctor';
    context.push('/reschedule/${apt.id}', extra: {
      'doctorId': apt.doctorId,
      'doctorName': doctorName,
      'specialty': apt.specialization ?? '',
    });
  }

  void _showCancelDialog(BuildContext context, AppointmentDto apt) {
    final l10n = AppLocalizations.of(context);
    final doctorName = apt.doctorFirst != null
        ? 'Dr. ${apt.doctorFirst} ${apt.doctorLast ?? ''}'.trim()
        : 'Doctor';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(l10n.t('cancelAppointment'), style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(
          'Cancel your appointment with $doctorName?',
          style: const TextStyle(fontSize: 14, color: AppColors.textLight2, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.t('keep'), style: const TextStyle(color: AppColors.textLight3)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              if (apt.id != null) {
                context.read<AppointmentsBloc>().add(CancelAppointment(apt.id!));
              }
            },
            child: Text(l10n.t('cancel'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Column(
        children: [
          GradientHeader(
            title: l10n.t('myAppointments'),
            subtitle: l10n.t('manageUpcomingVisits'),
            extraContent: [
              const SizedBox(height: 12),
              _buildTabBar(l10n),
            ],
          ),
          Expanded(
            child: BlocBuilder<AppointmentsBloc, AppointmentsState>(
              builder: (context, state) {
                if (state is AppointmentsLoading || state is AppointmentsInitial) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (state is AppointmentsError) {
                  return AppErrorView(
                    message: state.message,
                    onRetry: () => context.read<AppointmentsBloc>().add(LoadAppointments()),
                  );
                }
                final loaded = state is AppointmentsLoaded
                    ? state
                    : AppointmentsLoaded(upcoming: const [], past: const []);
                return TabBarView(
                  controller: _tabController,
                  children: [
                    _buildList(context, loaded.upcoming),
                    _buildList(context, loaded.past),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(AppLocalizations l10n) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white24,
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.all(3),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: AppColors.primary,
        unselectedLabelColor: Colors.white,
        labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        tabs: [
          Tab(text: l10n.t('upcoming')),
          Tab(text: l10n.t('past')),
        ],
      ),
    );
  }

  Widget _buildList(BuildContext context, List<AppointmentDto> items) {
    return RefreshIndicator(
      onRefresh: () async {
        context.read<AppointmentsBloc>().add(LoadAppointments());
        await context.read<AppointmentsBloc>().stream
            .firstWhere((s) => s is! AppointmentsLoading);
      },
      child: items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: 400,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('📋', style: TextStyle(fontSize: 48)),
                        const SizedBox(height: 16),
                        Text(
                          AppLocalizations.of(context).t('noAppointmentsYet'),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textLight1),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppLocalizations.of(context).t('recordsWillAppear'),
                          style: const TextStyle(fontSize: 14, color: AppColors.textLight3),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              itemCount: items.length,
              itemBuilder: (_, i) => _AppointmentCard(
                apt: items[i],
                onTap: () => context.push('/appointment/${items[i].id}', extra: items[i]),
                onCancel: () => _showCancelDialog(context, items[i]),
                onReschedule: () => _openReschedule(context, items[i]),
                onJoin: () async {
                  if (items[i].id != null) {
                    try {
                      await GetIt.I<UserRepository>().joinAppointment(items[i].id!);
                    } catch (_) {}
                    if (context.mounted) context.read<AppointmentsBloc>().add(LoadAppointments());
                  }
                },
              ),
            ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  final AppointmentDto apt;
  final VoidCallback onTap;
  final VoidCallback onCancel;
  final VoidCallback onReschedule;
  final VoidCallback onJoin;

  const _AppointmentCard({
    required this.apt,
    required this.onTap,
    required this.onCancel,
    required this.onReschedule,
    required this.onJoin,
  });

  BadgeType _badgeForStatus(String? status) => switch (status) {
    'confirmed'  => BadgeType.success,
    'pending'    => BadgeType.warning,
    'completed'  => BadgeType.info,
    'cancelled'  => BadgeType.danger,
    'no_show'    => BadgeType.pending,
    _            => BadgeType.pending,
  };

  Color _borderForStatus(String? status) => switch (status) {
    'confirmed'  => AppColors.primary,
    'pending'    => AppColors.warn,
    'completed'  => AppColors.blue,
    'cancelled'  => AppColors.danger,
    _            => AppColors.borderLight,
  };

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    try {
      final dt = DateTime.parse(raw).toLocal();
      return DateFormat('MMM d, yyyy').format(dt);
    } catch (_) {
      return raw;
    }
  }

  String _formatTime(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    try {
      final parts = raw.split(':');
      final h = int.parse(parts[0]);
      final m = int.parse(parts[1]);
      final dt = DateTime(2000, 1, 1, h, m);
      return DateFormat('h:mm a').format(dt);
    } catch (_) {
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final statusSide = BorderSide(color: _borderForStatus(apt.status), width: 4);

    final doctorName = apt.doctorFirst != null
        ? 'Dr. ${apt.doctorFirst} ${apt.doctorLast ?? ''}'.trim()
        : 'Doctor';
    final specialty = apt.specialization ?? 'Specialty';
    final dateStr = _formatDate(apt.appointmentDate);
    final timeStr = _formatTime(apt.startTime);
    final isFollowup = (apt.appointmentType ?? '').toLowerCase() == 'follow-up';
    final needsTime = isFollowup && (apt.startTime == null || apt.startTime!.isEmpty);
    final timeLabel = needsTime ? l10n.t('timeTbd') : timeStr;
    final dateLine = '📅  $dateStr${timeLabel.isNotEmpty ? ' · $timeLabel' : ''}';
    final statusLabel = apt.status != null
        ? apt.status![0].toUpperCase() + apt.status!.substring(1)
        : 'Unknown';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border(
          left: isRtl ? BorderSide.none : statusSide,
          right: isRtl ? statusSide : BorderSide.none,
        ),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    doctorName,
                    style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.textLight1,
                    ),
                  ),
                ),
                StatusBadge(label: statusLabel, type: _badgeForStatus(apt.status)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              specialty,
              style: const TextStyle(fontSize: 14, color: AppColors.textLight3),
            ),
            const SizedBox(height: 8),
            Text(
              dateLine,
              style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textLight2,
              ),
            ),
            if (apt.status != 'cancelled' &&
                apt.status != 'completed' &&
                apt.status != 'no_show') ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  if (apt.status == 'confirmed' && apt.patientJoinedAt != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.primary),
                      ),
                      child: Text(
                        l10n.t('joinedLabel'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ] else if (apt.status == 'confirmed' &&
                      apt.patientJoinedAt == null &&
                      apt.requireJoinNow != false) ...[
                    Expanded(
                      child: _ActionBtn(
                        label: l10n.t('joinNow'),
                        bg: AppColors.gradientPrimary,
                        fg: Colors.white,
                        onTap: onJoin,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: _ActionBtn(
                      label: needsTime
                          ? l10n.t('setApptTime')
                          : l10n.t('reschedule'),
                      bg: needsTime ? AppColors.gradientPrimary : null,
                      fg: needsTime ? Colors.white : AppColors.textLight2,
                      borderColor: needsTime ? null : AppColors.borderLight,
                      onTap: onReschedule,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ActionBtn(
                      label: l10n.t('cancel'),
                      bg: null,
                      fg: AppColors.danger,
                      borderColor: AppColors.danger,
                      onTap: onCancel,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final String label;
  final Gradient? bg;
  final Color fg;
  final Color? borderColor;
  final VoidCallback onTap;

  const _ActionBtn({
    required this.label,
    required this.bg,
    required this.fg,
    this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          gradient: bg,
          color: bg == null ? Colors.transparent : null,
          borderRadius: BorderRadius.circular(8),
          border: borderColor != null ? Border.all(color: borderColor!) : null,
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg),
          ),
        ),
      ),
    );
  }
}
