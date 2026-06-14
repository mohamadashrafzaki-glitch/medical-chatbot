import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../../../core/theme/app_theme.dart';
import '../../../data/models/appointment_dto.dart';
import '../../widgets/widgets.dart';

class AppointmentDetailPage extends StatelessWidget {
  final AppointmentDto apt;

  const AppointmentDetailPage({super.key, required this.apt});

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '—';
    try {
      return DateFormat('MMM d, yyyy').format(DateTime.parse(raw).toLocal());
    } catch (_) {
      return raw;
    }
  }

  BadgeType _badgeForStatus(String? status) => switch (status) {
        'confirmed' => BadgeType.success,
        'pending' => BadgeType.warning,
        'completed' => BadgeType.info,
        'cancelled' => BadgeType.danger,
        'no_show' => BadgeType.pending,
        _ => BadgeType.pending,
      };

  Color _accentForStatus(String? status) => switch (status) {
        'confirmed' => AppColors.primary,
        'pending' => AppColors.warn,
        'completed' => AppColors.blue,
        'cancelled' => AppColors.danger,
        _ => AppColors.borderLight,
      };

  @override
  Widget build(BuildContext context) {
    final doctorName = apt.doctorFirst != null
        ? 'Dr. ${apt.doctorFirst} ${apt.doctorLast ?? ''}'.trim()
        : 'Doctor';
    final statusLabel = apt.status != null
        ? apt.status![0].toUpperCase() + apt.status!.substring(1)
        : 'Unknown';
    final accent = _accentForStatus(apt.status);

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Column(
        children: [
          GradientHeader(
            title: 'Appointment Details',
            subtitle: apt.confirmationId != null ? 'Ref: ${apt.confirmationId}' : 'Details',
            leading: GestureDetector(
              onTap: () => context.pop(),
              child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DoctorCard(
                    doctorName: doctorName,
                    specialty: apt.specialization ?? 'Specialty',
                    statusLabel: statusLabel,
                    badgeType: _badgeForStatus(apt.status),
                    accent: accent,
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Appointment Info',
                    rows: [
                      _InfoRow(icon: Icons.calendar_today_rounded, label: 'Date', value: _formatDate(apt.appointmentDate)),
                      _InfoRow(
                        icon: Icons.access_time_rounded,
                        label: 'Time',
                        value: apt.startTime != null
                            ? '${apt.startTime}${apt.endTime != null ? ' – ${apt.endTime}' : ''}'
                            : '—',
                      ),
                      _InfoRow(
                        icon: Icons.medical_services_rounded,
                        label: 'Type',
                        value: apt.appointmentType != null
                            ? apt.appointmentType![0].toUpperCase() + apt.appointmentType!.substring(1)
                            : '—',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Payment',
                    rows: [
                      _InfoRow(
                        icon: Icons.attach_money_rounded,
                        label: 'Consultation Fee',
                        value: apt.consultationFee != null ? '\$${apt.consultationFee!.toStringAsFixed(2)}' : '—',
                      ),
                      _InfoRow(
                        icon: Icons.receipt_long_rounded,
                        label: 'Total Due',
                        value: apt.totalDue != null ? '\$${apt.totalDue!.toStringAsFixed(2)}' : '—',
                        bold: true,
                      ),
                    ],
                  ),
                  if (apt.notes != null && apt.notes!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _NotesCard(notes: apt.notes!),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DoctorCard extends StatelessWidget {
  final String doctorName;
  final String specialty;
  final String statusLabel;
  final BadgeType badgeType;
  final Color accent;

  const _DoctorCard({
    required this.doctorName,
    required this.specialty,
    required this.statusLabel,
    required this.badgeType,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: AppColors.gradientPrimary,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.person_rounded, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doctorName,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textLight1),
                ),
                const SizedBox(height: 3),
                Text(
                  specialty,
                  style: const TextStyle(fontSize: 14, color: AppColors.textLight3),
                ),
              ],
            ),
          ),
          StatusBadge(label: statusLabel, type: badgeType),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final List<_InfoRow> rows;

  const _SectionCard({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textLight3, letterSpacing: 0.5),
            ),
          ),
          const Divider(height: 1, color: AppColors.borderLight),
          ...rows.map((row) => _buildRow(row)),
        ],
      ),
    );
  }

  Widget _buildRow(_InfoRow row) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Icon(row.icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 12),
          Text(
            row.label,
            style: const TextStyle(fontSize: 14, color: AppColors.textLight3),
          ),
          const Spacer(),
          Text(
            row.value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: row.bold ? FontWeight.w700 : FontWeight.w600,
              color: AppColors.textLight1,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow {
  final IconData icon;
  final String label;
  final String value;
  final bool bold;

  const _InfoRow({required this.icon, required this.label, required this.value, this.bold = false});
}

class _NotesCard extends StatelessWidget {
  final String notes;

  const _NotesCard({required this.notes});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'NOTES',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textLight3, letterSpacing: 0.5),
          ),
          const SizedBox(height: 10),
          Text(
            notes,
            style: const TextStyle(fontSize: 14, color: AppColors.textLight2, height: 1.5),
          ),
        ],
      ),
    );
  }
}
