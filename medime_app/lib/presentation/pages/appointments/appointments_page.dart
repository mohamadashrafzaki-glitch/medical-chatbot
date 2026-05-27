import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/network/api_client.dart';

// Design tokens
const _kPrimary = Color(0xFF0D9488);
const _kTeal    = Color(0xFF00C9A7);
const _kBlue    = Color(0xFF1A7FFF);
const _kGrad    = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF00C9A7), Color(0xFF1A7FFF)],
);
const _kBg      = Color(0xFFF0F4F8);
const _kSurface = Color(0xFFFFFFFF);
const _kText    = Color(0xFF111827);
const _kText2   = Color(0xFF374151);
const _kText3   = Color(0xFF6B7280);
const _kBorder  = Color(0xFFE2E8F0);
const _kDanger  = Color(0xFFEF4444);
const _kSuccess = Color(0xFF10B981);
const _kWarn    = Color(0xFFF59E0B);

class AppointmentsPage extends StatefulWidget {
  const AppointmentsPage({super.key});

  @override
  State<AppointmentsPage> createState() => _AppointmentsPageState();
}

class _AppointmentsPageState extends State<AppointmentsPage> {
  List<Map<String, dynamic>> _all = [];
  bool _loading = true;
  String _filter = 'all';

  static const _filters = ['all', 'upcoming', 'completed', 'cancelled'];
  static const _filterLabels = {
    'all': 'All',
    'upcoming': 'Upcoming',
    'completed': 'Completed',
    'cancelled': 'Cancelled',
  };

  @override
  void initState() {
    super.initState();
    _loadAppointments();
  }

  Future<void> _loadAppointments() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final r = await getIt<ApiClient>().get('/appointments');
      if (mounted) {
        setState(() {
          _all = List<Map<String, dynamic>>.from(r.data ?? []);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _filtered {
    if (_filter == 'all') return _all;
    if (_filter == 'upcoming') {
      return _all.where((a) {
        final status = (a['status'] as String? ?? '').toLowerCase();
        return status == 'confirmed' || status == 'pending';
      }).toList();
    }
    return _all
        .where((a) =>
            (a['status'] as String? ?? '').toLowerCase() == _filter)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    return Scaffold(
      backgroundColor: _kBg,
      body: RefreshIndicator(
        color: _kPrimary,
        onRefresh: _loadAppointments,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            _GradientHeader(onBack: () => context.pop()),
            SliverToBoxAdapter(
              child: _FilterChipRow(
                selected: _filter,
                filters: _filters,
                labels: _filterLabels,
                onSelect: (f) => setState(() => _filter = f),
              ),
            ),
            if (_loading)
              const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: _kPrimary),
                ),
              )
            else if (items.isEmpty)
              const SliverFillRemaining(
                child: _EmptyState(),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) => _AppointmentCard(
                      appt: items[i],
                      onViewDetails: () => _showDetails(context, items[i]),
                    ),
                    childCount: items.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showDetails(BuildContext context, Map<String, dynamic> appt) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DetailsSheet(appt: appt),
    );
  }
}

// ── Gradient header ─────────────────────────────────────────────────────────

class _GradientHeader extends StatelessWidget {
  final VoidCallback onBack;
  const _GradientHeader({required this.onBack});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return SliverToBoxAdapter(
      child: Container(
        decoration: const BoxDecoration(gradient: _kGrad),
        padding: EdgeInsets.fromLTRB(4, top + 4, 16, 16),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: onBack,
            ),
            const Expanded(
              child: Text(
                'My Appointments',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Filter chip row ──────────────────────────────────────────────────────────

class _FilterChipRow extends StatelessWidget {
  final String selected;
  final List<String> filters;
  final Map<String, String> labels;
  final ValueChanged<String> onSelect;

  const _FilterChipRow({
    required this.selected,
    required this.filters,
    required this.labels,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _kSurface,
      padding: const EdgeInsets.fromLTRB(16, 12, 0, 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: filters.map((f) {
            final active = f == selected;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => onSelect(f),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: active ? _kPrimary : _kSurface,
                    border: Border.all(
                      color: active ? _kPrimary : _kBorder,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    labels[f] ?? f,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: active ? Colors.white : _kText3,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

// ── Appointment card ─────────────────────────────────────────────────────────

class _AppointmentCard extends StatelessWidget {
  final Map<String, dynamic> appt;
  final VoidCallback onViewDetails;

  const _AppointmentCard({
    required this.appt,
    required this.onViewDetails,
  });

  @override
  Widget build(BuildContext context) {
    final doctorName = appt['doctor_name'] as String? ??
        appt['doctor_full_name'] as String? ??
        'Unknown Doctor';
    final specialty = appt['specialty'] as String? ??
        appt['doctor_specialty'] as String? ??
        '';
    final dateStr  = _formatDate(appt['appointment_date'] as String?);
    final timeStr  = _formatTime(appt['start_time'] as String?);
    final status   = (appt['status'] as String? ?? 'pending').toLowerCase();
    final initials = _initials(doctorName);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Doctor row
            Row(
              children: [
                // Avatar
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    gradient: _kGrad,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initials,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doctorName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: _kText,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (specialty.isNotEmpty)
                        Text(
                          specialty,
                          style: const TextStyle(
                            fontSize: 13,
                            color: _kText3,
                          ),
                        ),
                    ],
                  ),
                ),
                _StatusChip(status: status),
              ],
            ),
            const SizedBox(height: 12),
            // Date + time row
            Row(
              children: [
                const Icon(Icons.calendar_today_outlined,
                    size: 14, color: _kText3),
                const SizedBox(width: 6),
                Text(
                  [dateStr, if (timeStr.isNotEmpty) timeStr]
                      .join(' · '),
                  style: const TextStyle(fontSize: 14, color: _kText2),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // View Details link
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: onViewDetails,
                child: const Text(
                  'View Details',
                  style: TextStyle(
                    fontSize: 13,
                    color: _kPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Status chip ──────────────────────────────────────────────────────────────

class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip({required this.status});

  Color get _bg {
    switch (status) {
      case 'confirmed': return _kSuccess;
      case 'completed': return _kSuccess;
      case 'cancelled': return _kDanger;
      case 'no_show':   return _kDanger;
      default:          return _kWarn; // pending
    }
  }

  String get _label {
    switch (status) {
      case 'confirmed': return 'Confirmed';
      case 'completed': return 'Completed';
      case 'cancelled': return 'Cancelled';
      case 'no_show':   return 'No Show';
      default:          return 'Pending';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

// ── Empty state ──────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Icon(Icons.calendar_today_outlined, size: 56, color: _kText3),
          SizedBox(height: 16),
          Text(
            'No appointments',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: _kText2,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Your appointments will appear here.',
            style: TextStyle(fontSize: 14, color: _kText3),
          ),
        ],
      ),
    );
  }
}

// ── Details bottom sheet ─────────────────────────────────────────────────────

class _DetailsSheet extends StatelessWidget {
  final Map<String, dynamic> appt;
  const _DetailsSheet({required this.appt});

  @override
  Widget build(BuildContext context) {
    final doctorName = appt['doctor_name'] as String? ??
        appt['doctor_full_name'] as String? ??
        'Unknown Doctor';
    final specialty  = appt['specialty'] as String? ??
        appt['doctor_specialty'] as String? ??
        '';
    final dateStr    = _formatDate(appt['appointment_date'] as String?);
    final timeStr    = _formatTime(appt['start_time'] as String?);
    final status     = (appt['status'] as String? ?? 'pending').toLowerCase();
    final reason     = appt['reason'] as String? ?? appt['notes'] as String? ?? '';
    final apptId     = appt['appointment_id'] as String? ??
        appt['id']?.toString() ??
        '';

    return Container(
      decoration: const BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, MediaQuery.of(context).padding.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle bar
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: _kBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Appointment Details',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _kText,
            ),
          ),
          const SizedBox(height: 16),
          _DetailRow(icon: Icons.person_outline,    label: 'Doctor',   value: doctorName),
          if (specialty.isNotEmpty)
            _DetailRow(icon: Icons.medical_services_outlined, label: 'Specialty', value: specialty),
          _DetailRow(icon: Icons.calendar_today_outlined, label: 'Date', value: dateStr),
          if (timeStr.isNotEmpty)
            _DetailRow(icon: Icons.access_time,     label: 'Time',     value: timeStr),
          _DetailRow(
            icon: Icons.info_outline,
            label: 'Status',
            valueWidget: _StatusChip(status: status),
          ),
          if (apptId.isNotEmpty)
            _DetailRow(icon: Icons.tag,             label: 'ID',       value: apptId),
          if (reason.isNotEmpty)
            _DetailRow(icon: Icons.notes,           label: 'Reason',   value: reason),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  final Widget? valueWidget;

  const _DetailRow({
    required this.icon,
    required this.label,
    this.value,
    this.valueWidget,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: _kText3),
          const SizedBox(width: 10),
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: _kText3),
            ),
          ),
          Expanded(
            child: valueWidget ??
                Text(
                  value ?? '',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _kText,
                  ),
                ),
          ),
        ],
      ),
    );
  }
}

// ── Helpers ──────────────────────────────────────────────────────────────────

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.length >= 2) {
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }
  return name.isNotEmpty ? name[0].toUpperCase() : '?';
}

String _formatDate(String? raw) {
  if (raw == null || raw.isEmpty) return '';
  try {
    final dt = DateTime.parse(raw);
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  } catch (_) {
    return raw;
  }
}

String _formatTime(String? raw) {
  if (raw == null || raw.isEmpty) return '';
  // Accepts "HH:mm:ss" or "HH:mm"
  try {
    final parts = raw.split(':');
    if (parts.length < 2) return raw;
    final h = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    final suffix = h < 12 ? 'AM' : 'PM';
    final hour   = h % 12 == 0 ? 12 : h % 12;
    return '$hour:${m.toString().padLeft(2, '0')} $suffix';
  } catch (_) {
    return raw;
  }
}
