import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/error_handler.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/locale/locale_bloc.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Map<String, dynamic>? _nextAppointment;
  Map<String, dynamic>? _lowStockMed;
  bool _loading = true;
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    // Run all three independently so a failure in one doesn't block the others.
    Map<String, dynamic>? nextAppt;
    Map<String, dynamic>? lowMed;
    int unread = 0;

    await Future.wait([
      () async {
        try {
          final r = await getIt<ApiClient>().get('/appointments',
              queryParams: {'upcoming': 'true', 'limit': '1'});
          final list = r.data as List? ?? [];
          if (list.isNotEmpty) nextAppt = list[0] as Map<String, dynamic>;
        } catch (_) {}
      }(),
      () async {
        try {
          final r = await getIt<ApiClient>().get('/medications');
          final meds = r.data as List? ?? [];
          final low = meds.where((m) {
            final stock = (m['stock_doses'] ?? 0) as int;
            final total = (m['total_doses'] ?? 1) as int;
            return total > 0 && stock / total < 0.3;
          }).toList();
          if (low.isNotEmpty) lowMed = low[0] as Map<String, dynamic>;
        } catch (_) {}
      }(),
      () async {
        try {
          unread = await getIt<NotificationRepository>().getUnreadCount();
        } catch (_) {}
      }(),
    ]);

    if (mounted) {
      setState(() {
        _nextAppointment = nextAppt;
        _lowStockMed = lowMed;
        _unreadCount = unread;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = context.watch<AuthBloc>().state;
    final u = state is Authenticated ? state.user : <String, dynamic>{};
    final userName = (u['first_name'] ?? u['firstName'] ?? 'User').toString();
    return RefreshIndicator(
        onRefresh: _loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 16, 20, MediaQuery.of(context).padding.bottom + 90),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // ── Header ──
            Row(children: [
              Tooltip(
                message: 'My profile',
                child: InkWell(
                  onTap: () => context.go('/profile'),
                  borderRadius: BorderRadius.circular(24),
                  child: CircleAvatar(radius: 22, backgroundColor: AppColors.success,
                    child: Text(userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700))),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.t('welcomeBack'), style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                Text(userName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ])),
              Tooltip(
                message: 'Notifications',
                child: InkWell(
                  onTap: () => context.go('/notifications'),
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(children: [
                    Container(padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: AppColors.navyBorder, shape: BoxShape.circle),
                      child: const Icon(Icons.notifications_outlined, size: 22)),
                    if (_unreadCount > 0)
                      PositionedDirectional(end: 6, top: 6, child: Container(width: 8, height: 8,
                        decoration: const BoxDecoration(color: AppColors.error, shape: BoxShape.circle))),
                  ]),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: Localizations.localeOf(context).languageCode == 'en' ? 'Switch to Arabic' : 'Switch to English',
                child: InkWell(
                  onTap: () => context.read<LocaleBloc>().toggleLocale(),
                  borderRadius: BorderRadius.circular(24),
                  child: Container(padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: AppColors.navyBorder, shape: BoxShape.circle),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.language, size: 18),
                      const SizedBox(width: 2),
                      Text(Localizations.localeOf(context).languageCode == 'en' ? 'AR' : 'EN',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 20),

            // ── Latest Alert (only if low stock) ──
            if (_lowStockMed != null) ...[
              Row(children: [
                Icon(Icons.bolt, color: AppColors.error, size: 20),
                const SizedBox(width: 4),
                Text(l.t('latestAlert'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 8),
              Material(
                color: AppColors.schedRed,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  onTap: () => context.go('/medications'),
                  borderRadius: BorderRadius.circular(16),
                  splashColor: AppColors.error.withValues(alpha: 0.12),
                  child: Ink(
                    decoration: BoxDecoration(color: AppColors.schedRed, borderRadius: BorderRadius.circular(16)),
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 20),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Low stock: ${_lowStockMed!['name'] ?? 'Medication'}',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                        Text('Tap to manage refill.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ])),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],

            // ── Next Appointment ──
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border)),
              child: _loading
                ? _AppointmentSkeleton()
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.medical_services_outlined, color: AppColors.accent, size: 20),
                      const SizedBox(width: 8),
                      Text(l.t('nextAppointment'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ]),
                    const SizedBox(height: 12),
                    if (_nextAppointment != null) ...[
                      Text(
                        '${_nextAppointment!['doctor_first'] ?? ''} ${_nextAppointment!['doctor_last'] ?? 'Doctor'}'.trim(),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      Text(
                        '${_nextAppointment!['appointment_date'] ?? ''} ${formatTime(_nextAppointment!['start_time'])}'.trim(),
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                    ] else
                      Text('No upcoming appointments',
                        style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                    const SizedBox(height: 12),
                    SizedBox(width: double.infinity, child: OutlinedButton(
                      onPressed: () => context.go('/schedule'),
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.primary,
                        side: BorderSide(color: AppColors.primary.withValues(alpha: 0.3))),
                      child: Text(l.t('viewFullSchedule')),
                    )),
                  ]),
            ),
            const SizedBox(height: 24),

            // ── Action Grid ──
            if (_loading)
              GridView.count(
                crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.15,
                children: List.generate(9, (_) => const _ShimmerBox(width: double.infinity, height: double.infinity, radius: 16)),
              )
            else
            GridView.count(
              crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.15,
              children: [
                _ActionCard(label: l.t('mySchedule'), desc: l.t('myScheduleDesc'),
                  icon: Icons.calendar_month, color: AppColors.cardPurple, onTap: () => context.go('/schedule')),
                _ActionCard(label: l.t('bookMe'), desc: l.t('bookMeDesc'),
                  icon: Icons.medical_services, color: AppColors.cardTeal, onTap: () => context.go('/booking')),
                _ActionCard(label: l.t('myMedication'), desc: l.t('myMedicationDesc'),
                  icon: Icons.medication, color: AppColors.cardCyan, onTap: () => context.go('/medications')),
                _ActionCard(label: l.t('myReports'), desc: l.t('myReportsDesc'),
                  icon: Icons.assignment, color: AppColors.cardIndigo, onTap: () => context.go('/reports')),
                _ActionCard(label: l.t('familyCare'), desc: l.t('familyCareDesc'),
                  icon: Icons.people, color: AppColors.cardOrange, onTap: () => context.go('/family')),
                _ActionCard(label: l.t('doctorBot'), desc: l.t('doctorBotDesc'),
                  icon: Icons.smart_toy, color: AppColors.cardPink, onTap: () => context.go('/chatbot')),
                _ActionCard(label: l.t('mySummary'), desc: l.t('mySummaryDesc'),
                  icon: Icons.summarize, color: AppColors.cardRose, onTap: () => context.go('/summary')),
                _ActionCard(label: l.t('labResults'), desc: l.t('labResultsDesc'),
                  icon: Icons.science, color: const Color(0xFF0D9488), onTap: () => context.go('/lab-results')),
                _ActionCard(label: l.t('orderMedications'), desc: l.t('orderMedicationsDesc'),
                  icon: Icons.local_pharmacy, color: const Color(0xFF7C3AED), onTap: () => context.go('/pharmacy-order')),
                _ActionCard(label: 'Medical History', desc: 'Timeline of visits & results',
                  icon: Icons.history_edu_rounded, color: const Color(0xFF0F766E), onTap: () => context.go('/medical-history')),
              ],
            ),
          ]),
        ),
      );
  }
}

class _ShimmerBox extends StatefulWidget {
  final double width;
  final double height;
  final double radius;
  const _ShimmerBox({required this.width, required this.height, this.radius = 8});
  @override
  State<_ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<_ShimmerBox> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.35, end: 0.75).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _anim,
    builder: (_, __) => Container(
      width: widget.width == double.infinity ? null : widget.width,
      height: widget.height == double.infinity ? null : widget.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.radius),
        color: AppColors.navyBorder.withValues(alpha: _anim.value),
      ),
    ),
  );
}

class _AppointmentSkeleton extends StatelessWidget {
  const _AppointmentSkeleton();
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(children: [
        const _ShimmerBox(width: 20, height: 20, radius: 4),
        const SizedBox(width: 8),
        const _ShimmerBox(width: 130, height: 16),
      ]),
      const SizedBox(height: 14),
      const _ShimmerBox(width: double.infinity, height: 16),
      const SizedBox(height: 6),
      const _ShimmerBox(width: 110, height: 12),
      const SizedBox(height: 14),
      const _ShimmerBox(width: double.infinity, height: 36, radius: 8),
    ],
  );
}

class _ActionCard extends StatelessWidget {
  final String label, desc;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({required this.label, required this.desc, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        splashColor: Colors.white.withValues(alpha: 0.18),
        highlightColor: Colors.white.withValues(alpha: 0.08),
        child: Ink(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 4))],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Icon(icon, color: Colors.white.withValues(alpha: 0.9), size: 24),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(desc, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 10),
                maxLines: 2, overflow: TextOverflow.ellipsis),
            ]),
          ]),
        ),
      ),
    );
  }
}
