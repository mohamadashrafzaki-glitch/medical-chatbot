import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/repositories/auth_repository.dart';

class DoctorDetailPage extends StatefulWidget {
  final String doctorId;
  const DoctorDetailPage({super.key, required this.doctorId});
  @override State<DoctorDetailPage> createState() => _DoctorDetailPageState();
}

class _DoctorDetailPageState extends State<DoctorDetailPage> {
  final _doctorRepo = getIt<DoctorRepository>();
  Map<String, dynamic>? _doctor;
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try { _doctor = await _doctorRepo.getDoctorDetail(widget.doctorId); } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_doctor == null) return const Scaffold(body: Center(child: Text('Doctor not found')));
    final d = _doctor!;
    return Scaffold(
      appBar: AppBar(title: const Text('Doctor Details')),
      body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: CircleAvatar(radius: 48, backgroundColor: AppColors.primary,
          child: Text('${d['first_name']?[0] ?? ''}${d['last_name']?[0] ?? ''}',
            style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)))),
        const SizedBox(height: 16),
        Center(child: Text('Dr. ${d['first_name']} ${d['last_name']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
        Center(child: Text(d['specialization'] ?? '', style: TextStyle(fontSize: 15, color: AppColors.textSecondary))),
        const SizedBox(height: 24),
        _InfoRow(icon: Icons.school, label: 'Education', value: d['education'] ?? 'N/A'),
        _InfoRow(icon: Icons.workspace_premium, label: 'Fellowship', value: d['fellowship'] ?? 'N/A'),
        _InfoRow(icon: Icons.timer, label: 'Experience', value: '${d['experience_years']} Years'),
        _InfoRow(icon: Icons.attach_money, label: 'Price', value: '\$${d['consultation_price']}'),
        const SizedBox(height: 24),
        if (d['bio'] != null) ...[
          const Text('About', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(d['bio'], style: TextStyle(color: AppColors.textSecondary, height: 1.5)),
        ],
        const SizedBox(height: 32),
        SizedBox(width: double.infinity, height: 52, child: ElevatedButton(
          onPressed: () { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Appointment booked! (Mock)'))); },
          child: const Text('Book Appointment', style: TextStyle(fontSize: 16)))),
      ])),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon; final String label, value;
  const _InfoRow({required this.icon, required this.label, required this.value});
  @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12),
    child: Row(children: [
      Icon(icon, size: 20, color: AppColors.primary), const SizedBox(width: 12),
      Text('$label: ', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      Expanded(child: Text(value, style: TextStyle(color: AppColors.textSecondary, fontSize: 14))),
    ]));
}
