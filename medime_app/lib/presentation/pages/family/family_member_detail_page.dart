import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/repositories/auth_repository.dart';

class FamilyMemberDetailPage extends StatefulWidget {
  final bool isSelf;
  final Map<String, dynamic> data; // profile (self) or family_member row
  const FamilyMemberDetailPage({super.key, required this.isSelf, required this.data});
  @override State<FamilyMemberDetailPage> createState() => _FamilyMemberDetailPageState();
}

class _FamilyMemberDetailPageState extends State<FamilyMemberDetailPage> {
  final _userRepo = getIt<UserRepository>();
  final _medRepo  = getIt<MedicationRepository>();

  List _medications = [];
  List _appointments = [];
  List _reports = [];
  bool _loading = true;

  @override
  void initState() { super.initState(); if (widget.isSelf) _load(); else setState(() => _loading = false); }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _medRepo.getMedications(),
        _userRepo.getAppointments(status: 'confirmed'),
        _userRepo.getReports(),
      ]);
      if (mounted) setState(() {
        _medications  = results[0];
        _appointments = results[1];
        _reports      = results[2];
        _loading      = false;
      });
    } catch (_) { if (mounted) setState(() => _loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final isSelf = widget.isSelf;

    final first = isSelf ? (d['first_name'] ?? '') : '';
    final last  = isSelf ? (d['last_name']  ?? '') : '';
    final String name = isSelf
        ? '$first $last'.trim().ifEmpty('You')
        : (d['name'] as String? ?? 'Family Member');
    final initials = name.split(' ').where((w) => w.isNotEmpty)
        .map((w) => w[0]).take(2).join().toUpperCase();

    final blood  = (isSelf ? d['blood_type']   : d['blood_type'])   ?? '';
    final dob    = (isSelf ? d['date_of_birth'] : d['date_of_birth']);
    final String relationship = isSelf ? 'Self' : (d['relationship'] as String? ?? '');
    final primaryDoctor = isSelf ? null : (d['primary_doctor'] as String?);
    final chronic = isSelf ? (d['chronic_diseases'] as String?) : null;
    final operations = isSelf ? (d['previous_operations'] as String?) : null;
    final transplants  = isSelf ? (d['transplants'] as String?) : null;
    final organDonor   = isSelf && (d['organ_donor'] == true);

    String? dobFormatted;
    int? age;
    if (dob != null) {
      try {
        final dt = DateTime.parse(dob);
        final t  = DateTime.now();
        age = t.year - dt.year - ((t.month < dt.month || (t.month == dt.month && t.day < dt.day)) ? 1 : 0);
        dobFormatted = _monthName(dt.month) + ' ${dt.day}, ${dt.year}';
      } catch (_) {}
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: CustomScrollView(slivers: [
        // ── App bar / header ──
        SliverAppBar(
          expandedHeight: 200,
          pinned: true,
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          flexibleSpace: FlexibleSpaceBar(
            background: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [AppColors.primary, const Color(0xFF1D4ED8)],
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  CircleAvatar(radius: 40, backgroundColor: Colors.white.withOpacity(0.25),
                    child: Text(initials.isEmpty ? '?' : initials,
                      style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700))),
                  const SizedBox(height: 12),
                  Text(name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(relationship, style: const TextStyle(color: Colors.white, fontSize: 13)),
                  ),
                ]),
              )),
            ),
          ),

        if (_loading)
          const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
        else
          SliverList(delegate: SliverChildListDelegate([
            const SizedBox(height: 16),

            // ── Basic info row ──
            if (dobFormatted != null || blood.isNotEmpty)
              _Section(children: [
                Row(children: [
                  if (dobFormatted != null)
                    Expanded(child: _InfoTile(
                      icon: Icons.cake_outlined, label: 'DATE OF BIRTH',
                      value: dobFormatted!, sub: age != null ? '$age years old' : null,
                    )),
                  if (blood.isNotEmpty)
                    Expanded(child: _InfoTile(
                      icon: Icons.bloodtype_outlined, label: 'BLOOD TYPE',
                      value: blood, iconColor: Colors.red,
                    )),
                ]),
              ]),

            // ── Primary Doctor (family member) ──
            if (!isSelf && primaryDoctor != null && primaryDoctor.isNotEmpty)
              _Section(children: [
                _SectionTitle('Primary Doctor', Icons.medical_services_outlined),
                _ListTile2(leading: Icons.person_outlined, title: primaryDoctor, subtitle: 'General Practitioner'),
              ]),

            // ── Medical info (self only) ──
            if (isSelf && (chronic != null || operations != null || transplants != null || organDonor))
              _Section(children: [
                _SectionTitle('Medical Information', Icons.monitor_heart_outlined),
                if (chronic != null && chronic.isNotEmpty)
                  _LabelRow('Known Conditions', chronic),
                if (operations != null && operations.isNotEmpty)
                  _LabelRow('Previous Operations', operations),
                if (transplants != null && transplants.isNotEmpty)
                  _LabelRow('Transplants', transplants),
                if (organDonor)
                  _DonorBadge(),
              ]),

            // ── Upcoming Appointments (self only) ──
            if (isSelf && _appointments.isNotEmpty)
              _Section(children: [
                _SectionTitle('Upcoming Appointments', Icons.calendar_month_outlined),
                ..._appointments.take(3).map((a) => _AppointmentCard(a)),
              ]),

            // ── Current Medications (self only) ──
            if (isSelf && _medications.isNotEmpty)
              _Section(children: [
                _SectionTitle('Current Medications', Icons.medication_outlined),
                ..._medications.take(4).map((m) => _MedCard(m)),
              ]),

            // ── Recent Records (self only) ──
            if (isSelf && _reports.isNotEmpty)
              _Section(children: [
                _SectionTitle('Recent Records', Icons.folder_outlined),
                ..._reports.take(3).map((r) => _ReportTile(r)),
              ]),

            // ── Empty state for member ──
            if (!isSelf)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.primary.withOpacity(0.15)),
                  ),
                  child: Column(children: [
                    Icon(Icons.health_and_safety_outlined, size: 40, color: AppColors.primary),
                    const SizedBox(height: 12),
                    const Text('Limited Info Available', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 6),
                    Text(
                      'Full medical data is only visible when this family member joins MediMe and links their account.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.5),
                    ),
                  ]),
                ),
              ),

            const SizedBox(height: 32),
          ])),
      ]),
    );
  }

  String _monthName(int m) => const ['','January','February','March','April','May','June',
      'July','August','September','October','November','December'][m];
}

// ── Layout helpers ─────────────────────────────────────────────────────────

class _Section extends StatelessWidget {
  final List<Widget> children;
  const _Section({required this.children});
  @override Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
  );
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionTitle(this.title, this.icon);
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(children: [
      Icon(icon, size: 18, color: AppColors.primary),
      const SizedBox(width: 8),
      Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
    ]),
  );
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final String? sub;
  final Color? iconColor;
  const _InfoTile({required this.icon, required this.label, required this.value, this.sub, this.iconColor});
  @override Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, size: 20, color: iconColor ?? AppColors.primary),
    const SizedBox(width: 10),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textSecondary, letterSpacing: 0.5)),
      const SizedBox(height: 2),
      Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
      if (sub != null) Text(sub!, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
    ])),
  ]);
}

class _LabelRow extends StatelessWidget {
  final String label, value;
  const _LabelRow(this.label, this.value);
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
      const SizedBox(height: 2),
      Text(value, style: TextStyle(fontSize: 14, color: AppColors.textPrimary, height: 1.4)),
    ]),
  );
}

class _DonorBadge extends StatelessWidget {
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.red.withOpacity(0.06),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Colors.red.withOpacity(0.2)),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.favorite, size: 16, color: Colors.red),
      const SizedBox(width: 8),
      const Text('Registered Organ Donor', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600, fontSize: 13)),
    ]),
  );
}

class _ListTile2 extends StatelessWidget {
  final IconData leading;
  final String title, subtitle;
  const _ListTile2({required this.leading, required this.title, required this.subtitle});
  @override Widget build(BuildContext context) => Row(children: [
    Container(padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.08), borderRadius: BorderRadius.circular(10)),
      child: Icon(leading, size: 20, color: AppColors.primary)),
    const SizedBox(width: 12),
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      Text(subtitle, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
    ]),
  ]);
}

// ── Appointment card ────────────────────────────────────────────────────────

String _fmtTime(String? t) {
  if (t == null || t.isEmpty) return '';
  try {
    final parts = t.split(':');
    int h = int.parse(parts[0]);
    final m = parts.length > 1 ? parts[1] : '00';
    final ampm = h >= 12 ? 'PM' : 'AM';
    h = h % 12; if (h == 0) h = 12;
    return '$h:$m $ampm';
  } catch (_) { return t; }
}

String _fmtDate(String? d) {
  if (d == null || d.isEmpty) return '';
  try {
    final dt = DateTime.parse(d);
    const months = ['','Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${months[dt.month]} ${dt.day}, ${dt.year}';
  } catch (_) { return d; }
}

class _AppointmentCard extends StatelessWidget {
  final Map<String, dynamic> appt;
  const _AppointmentCard(this.appt);
  @override Widget build(BuildContext context) {
    final drFirst = appt['doctor_first'] ?? '';
    final drLast  = appt['doctor_last']  ?? '';
    final spec    = appt['specialization'] ?? '';
    final date    = appt['appointment_date'] ?? '';
    final time    = appt['start_time'] ?? '';
    final status  = appt['status'] ?? '';
    final statusColor = status == 'confirmed' ? const Color(0xFF16A34A) : AppColors.textSecondary;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withOpacity(0.15)),
      ),
      child: Row(children: [
        Container(padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.primary)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_fmtTime(time), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          Text('Dr. $drFirst $drLast', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          if (spec.isNotEmpty) Text(spec, style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          Text(_fmtDate(date), style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
          child: Text(status[0].toUpperCase() + status.substring(1),
            style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

// ── Medication card ─────────────────────────────────────────────────────────

class _MedCard extends StatelessWidget {
  final Map<String, dynamic> med;
  const _MedCard(this.med);
  String _formatTime(String? t) {
    if (t == null || t.isEmpty) return '';
    try {
      final parts = t.split(':');
      int h = int.parse(parts[0]);
      final m = parts.length > 1 ? parts[1] : '00';
      final ampm = h >= 12 ? 'PM' : 'AM';
      h = h % 12;
      if (h == 0) h = 12;
      return '$h:$m $ampm';
    } catch (_) { return t; }
  }

  @override Widget build(BuildContext context) {
    final name     = med['medication_name'] ?? med['name'] ?? '';
    final dosage   = med['dosage'] ?? '';
    final freq     = med['frequency'] ?? '';
    final taken    = (med['doses_taken'] as num? ?? 0).toInt();
    final total    = (med['total_doses']  as num? ?? 0).toInt();
    final lowStock = total > 0 && taken >= total * 0.85;
    final progress = total > 0 ? (taken / total).clamp(0.0, 1.0) : 0.0;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FFF4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF16A34A).withOpacity(0.15)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: const Color(0xFF16A34A).withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: const Icon(Icons.medication_outlined, size: 18, color: Color(0xFF16A34A))),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            Text('$dosage · $freq', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          ])),
          if (lowStock)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
              child: const Text('Low Stock', style: TextStyle(color: Colors.orange, fontSize: 11, fontWeight: FontWeight.w600)),
            ),
        ]),
        if (total > 0) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: progress,
            backgroundColor: Colors.grey.shade200,
            color: progress > 0.85 ? Colors.orange : const Color(0xFF16A34A),
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 4),
          Text('$taken / $total doses', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ],
      ]),
    );
  }
}

// ── Report tile ─────────────────────────────────────────────────────────────

class _ReportTile extends StatelessWidget {
  final Map<String, dynamic> report;
  const _ReportTile(this.report);
  @override Widget build(BuildContext context) {
    final title = report['title'] ?? report['report_type'] ?? 'Report';
    final date  = report['report_date'] ?? report['created_at'] ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        Icon(Icons.description_outlined, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          if (date.isNotEmpty) Text(date.toString().split('T')[0],
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ])),
        Icon(Icons.download_outlined, size: 20, color: AppColors.textLight),
      ]),
    );
  }
}

extension _StringX on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
