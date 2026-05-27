import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/error_handler.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../widgets/widgets.dart';

// ── Design tokens (ui-proposal-4-screens Screen 03) ──────────────────────────
const _kGrad = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF00C9A7), Color(0xFF1A7FFF)],
);
const _kSurface  = Color(0xFFFFFFFF);
const _kText     = Color(0xFF111827);
const _kText3    = Color(0xFF6B7280);
const _kBorder   = Color(0xFFE2E8F0);
const _kDanger   = Color(0xFFEF4444);
const _kDangerBg = Color(0xFFFEF2F2);
const _kPrimary  = Color(0xFF0D9488);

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
    final u = state is Authenticated ? state.user : null;
    final userName = u?.firstName ?? 'User';
    final topPad = MediaQuery.of(context).padding.top;
    final botPad = MediaQuery.of(context).padding.bottom;

    return RefreshIndicator(
      onRefresh: _loadData,
      color: _kPrimary,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // ── Gradient header ──────────────────────────────────────────────
          SliverToBoxAdapter(
            child: _GradientHeader(
              userName: userName,
              unreadCount: _unreadCount,
              topPad: topPad,
              onNotificationTap: () => context.go('/notifications'),
              onProfileTap: () => context.go('/profile'),
            ),
          ),

          // ── Scrollable body ──────────────────────────────────────────────
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, botPad + 90),
            sliver: SliverList(
              delegate: SliverChildListDelegate([

                // ── Urgent action card (low stock) ─────────────────────────
                if (_lowStockMed != null) ...[
                  _UrgentCard(
                    icon: Icons.warning_amber_rounded,
                    title: 'Low Stock Alert',
                    subtitle: 'Low stock: ${_lowStockMed!['name'] ?? 'Medication'} — tap to manage refill.',
                    onTap: () => context.go('/medications'),
                  ),
                  const SizedBox(height: 12),
                ],

                // ── Next appointment urgent card (if within 4 h) ───────────
                if (!_loading && _nextAppointment != null) ...[
                  Builder(builder: (ctx) {
                    final apptDate = _nextAppointment!['appointment_date'] as String? ?? '';
                    final apptTime = _nextAppointment!['start_time'] as String? ?? '';
                    final isUrgent = _isWithinHours(apptDate, apptTime, 4);
                    if (!isUrgent) return const SizedBox.shrink();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _UrgentCard(
                          icon: Icons.access_time_rounded,
                          title: 'Upcoming appointment soon',
                          subtitle:
                              'Dr. ${_nextAppointment!['doctor_first'] ?? ''} ${_nextAppointment!['doctor_last'] ?? 'Doctor'} — $apptDate ${formatTime(apptTime)}',
                          onTap: () => context.go('/schedule'),
                        ),
                        const SizedBox(height: 12),
                      ],
                    );
                  }),
                ],

                // ── Quick Actions label ────────────────────────────────────
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Quick Actions',
                    style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700, color: _kText,
                    ),
                  ),
                ),

                // ── 2×2 quick-access grid ──────────────────────────────────
                _loading
                    ? GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.25,
                        children: List.generate(
                          4,
                          (_) => const AppShimmerBox(
                            width: double.infinity, height: double.infinity, radius: 16,
                          ),
                        ),
                      )
                    : GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.25,
                        children: [
                          _QuickActionCard(
                            icon: Icons.calendar_month,
                            label: 'Book Appointment',
                            onTap: () => context.go('/booking'),
                          ),
                          _QuickActionCard(
                            icon: Icons.history_edu_rounded,
                            label: 'Medical History',
                            onTap: () => context.go('/medical-history'),
                          ),
                          _QuickActionCard(
                            icon: Icons.medication,
                            label: 'My Prescriptions',
                            onTap: () => context.go('/medications'),
                          ),
                          _QuickActionCard(
                            icon: Icons.science,
                            label: 'Lab Results',
                            onTap: () => context.go('/lab-results'),
                          ),
                        ],
                      ),

                const SizedBox(height: 24),

                // ── Upcoming Appointments section title ────────────────────
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Upcoming Appointments',
                    style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700, color: _kText,
                    ),
                  ),
                ),

                // ── Appointments list ──────────────────────────────────────
                if (_loading)
                  Column(children: List.generate(2, (_) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppShimmerBox(width: double.infinity, height: 88, radius: 16),
                  )))
                else if (_nextAppointment == null)
                  _EmptyAppointments(onBook: () => context.go('/booking'))
                else
                  _AppointmentCard(appointment: _nextAppointment!),

                const SizedBox(height: 8),

                // ── More actions: secondary grid (rest of original tiles) ──
                const Padding(
                  padding: EdgeInsets.only(top: 8, bottom: 10),
                  child: Text(
                    'More',
                    style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700, color: _kText,
                    ),
                  ),
                ),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.55,
                  children: [
                    _SecondaryCard(
                      icon: Icons.smart_toy,
                      label: l.t('doctorBot'),
                      color: const Color(0xFF0D9488),
                      onTap: () => context.go('/chatbot'),
                    ),
                    _SecondaryCard(
                      icon: Icons.calendar_month,
                      label: l.t('mySchedule'),
                      color: const Color(0xFF1A7FFF),
                      onTap: () => context.go('/schedule'),
                    ),
                    _SecondaryCard(
                      icon: Icons.people,
                      label: l.t('familyCare'),
                      color: const Color(0xFF7C3AED),
                      onTap: () => context.go('/family'),
                    ),
                    _SecondaryCard(
                      icon: Icons.local_pharmacy,
                      label: l.t('orderMedications'),
                      color: const Color(0xFFEA580C),
                      onTap: () => context.go('/pharmacy-order'),
                    ),
                    _SecondaryCard(
                      icon: Icons.assignment,
                      label: l.t('myReports'),
                      color: const Color(0xFF0E7490),
                      onTap: () => context.go('/reports'),
                    ),
                    _SecondaryCard(
                      icon: Icons.summarize,
                      label: l.t('mySummary'),
                      color: const Color(0xFF6D28D9),
                      onTap: () => context.go('/summary'),
                    ),
                  ],
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  /// Returns true when the appointment is within [hours] from now.
  bool _isWithinHours(String date, String time, int hours) {
    try {
      final parts = time.split(':');
      final h = int.parse(parts[0]);
      final m = parts.length > 1 ? int.parse(parts[1]) : 0;
      final appt = DateTime.parse(date).add(Duration(hours: h, minutes: m));
      final diff = appt.difference(DateTime.now());
      return diff.inMinutes >= 0 && diff.inHours < hours;
    } catch (_) {
      return false;
    }
  }
}

// ── Gradient header widget ────────────────────────────────────────────────────
class _GradientHeader extends StatelessWidget {
  final String userName;
  final int unreadCount;
  final double topPad;
  final VoidCallback onNotificationTap;
  final VoidCallback onProfileTap;

  const _GradientHeader({
    required this.userName,
    required this.unreadCount,
    required this.topPad,
    required this.onNotificationTap,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: _kGrad),
      padding: EdgeInsets.fromLTRB(20, topPad + 14, 20, 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Greeting text
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // EKG wordmark row
                Row(children: [
                  _EkgIcon(),
                  const SizedBox(width: 6),
                  RichText(
                    text: const TextSpan(
                      text: 'Medi',
                      style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white,
                      ),
                      children: [
                        TextSpan(
                          text: 'Me',
                          style: TextStyle(color: Color(0xFFA5F3FC)),
                        ),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                const Text(
                  'Good morning,',
                  style: TextStyle(
                    fontSize: 14, color: Color(0xCCFFFFFF),
                  ),
                ),
                Text(
                  '$userName 👋',
                  style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          // Right: notification bell + avatar
          Column(
            children: [
              // Notification bell
              GestureDetector(
                onTap: onNotificationTap,
                child: Stack(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.notifications_outlined,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    if (unreadCount > 0)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFBBF24),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Avatar
              GestureDetector(
                onTap: onProfileTap,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.5),
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Minimal EKG line icon ─────────────────────────────────────────────────────
class _EkgIcon extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(20, 16),
      painter: _EkgPainter(),
    );
  }
}

class _EkgPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, h * 0.8)
      ..lineTo(w * 0.22, h * 0.8)
      ..lineTo(w * 0.35, h * 0.1)
      ..lineTo(w * 0.48, h)
      ..lineTo(w * 0.58, h * 0.1)
      ..lineTo(w * 0.65, h * 0.8)
      ..lineTo(w, h * 0.8);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ── Urgent / warning card ─────────────────────────────────────────────────────
class _UrgentCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _UrgentCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _kDangerBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _kDanger, width: 2),
        ),
        child: Row(
          children: [
            Icon(icon, color: _kDanger, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _kDanger,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C)),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: _kDanger, size: 18),
          ],
        ),
      ),
    );
  }
}

// ── Quick action card (2×2 grid) ──────────────────────────────────────────────
class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _kSurface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        splashColor: _kPrimary.withValues(alpha: 0.08),
        highlightColor: _kPrimary.withValues(alpha: 0.04),
        child: Ink(
          decoration: BoxDecoration(
            color: _kSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _kBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0D000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Gradient icon box
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: _kGrad,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Colors.white, size: 22),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _kText,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Upcoming appointment card ─────────────────────────────────────────────────
class _AppointmentCard extends StatelessWidget {
  final Map<String, dynamic> appointment;

  const _AppointmentCard({required this.appointment});

  @override
  Widget build(BuildContext context) {
    final doctorName =
        '${appointment['doctor_first'] ?? ''} ${appointment['doctor_last'] ?? 'Doctor'}'.trim();
    final specialty = appointment['specialty'] as String? ?? 'General Practice';
    final date = appointment['appointment_date'] as String? ?? '';
    final time = formatTime(appointment['start_time'] as String?);
    final status = appointment['status'] as String? ?? 'confirmed';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kBorder),
        boxShadow: const [
          BoxShadow(color: Color(0x0A000000), blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          // Gradient icon
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: _kGrad,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.medical_services_outlined, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dr. $doctorName',
                  style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700, color: _kText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  specialty,
                  style: const TextStyle(fontSize: 12, color: _kText3),
                ),
                const SizedBox(height: 4),
                Text(
                  '$date · $time',
                  style: const TextStyle(fontSize: 12, color: _kText3),
                ),
              ],
            ),
          ),
          // Status chip
          _StatusChip(status: status),
        ],
      ),
    );
  }
}

// ── Status chip ───────────────────────────────────────────────────────────────
class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    switch (status.toLowerCase()) {
      case 'confirmed':
        bg = const Color(0xFFD1FAE5);
        fg = const Color(0xFF065F46);
        break;
      case 'pending':
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFF92400E);
        break;
      case 'cancelled':
      case 'no_show':
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFF991B1B);
        break;
      default:
        bg = const Color(0xFFEFF6FF);
        fg = const Color(0xFF1E40AF);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status[0].toUpperCase() + status.substring(1).toLowerCase(),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

// ── Empty appointments state ──────────────────────────────────────────────────
class _EmptyAppointments extends StatelessWidget {
  final VoidCallback onBook;
  const _EmptyAppointments({required this.onBook});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kBorder),
      ),
      child: Column(
        children: [
          const Icon(Icons.calendar_today_outlined, size: 36, color: _kText3),
          const SizedBox(height: 8),
          const Text(
            'No upcoming appointments',
            style: TextStyle(fontSize: 14, color: _kText3),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onBook,
              style: OutlinedButton.styleFrom(
                foregroundColor: _kPrimary,
                side: const BorderSide(color: _kPrimary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Book Appointment'),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Secondary action card (full-color, smaller) ───────────────────────────────
class _SecondaryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _SecondaryCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        splashColor: Colors.white.withValues(alpha: 0.15),
        highlightColor: Colors.white.withValues(alpha: 0.06),
        child: Ink(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.3),
                blurRadius: 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: Colors.white.withValues(alpha: 0.9), size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
