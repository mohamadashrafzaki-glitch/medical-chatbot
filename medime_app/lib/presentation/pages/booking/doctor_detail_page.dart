import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/error_handler.dart';
import '../../../data/repositories/auth_repository.dart';
import 'booking_result_page.dart';

class DoctorDetailPage extends StatefulWidget {
  final String doctorId;
  const DoctorDetailPage({super.key, required this.doctorId});
  @override State<DoctorDetailPage> createState() => _DoctorDetailPageState();
}

class _DoctorDetailPageState extends State<DoctorDetailPage> {
  final _doctorRepo = getIt<DoctorRepository>();
  final _api = getIt<ApiClient>();
  Map<String, dynamic>? _doctor;
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try { _doctor = await _doctorRepo.getDoctorDetail(widget.doctorId); } catch (_) {}
    setState(() => _loading = false);
  }

  Future<void> _showBookingSheet() async {
    DateTime? selectedDate;
    String? selectedTime;

    final timeSlots = ['09:00', '09:30', '10:00', '10:30', '11:00', '11:30',
      '14:00', '14:30', '15:00', '15:30', '16:00', '16:30'];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            Text('Book Appointment', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            Text('Dr. ${_doctor!['first_name']} ${_doctor!['last_name']}',
              style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
            const SizedBox(height: 24),

            const Text('Select Date', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final date = await showDatePicker(
                  context: ctx,
                  initialDate: DateTime.now().add(const Duration(days: 1)),
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 60)),
                );
                if (date != null) setSheetState(() => selectedDate = date);
              },
              icon: const Icon(Icons.calendar_today, size: 16),
              label: Text(selectedDate == null
                ? 'Choose a date'
                : '${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year}'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 44)),
            ),

            const SizedBox(height: 20),
            const Text('Select Time', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: timeSlots.map((t) => ChoiceChip(
              label: Text(t),
              selected: selectedTime == t,
              onSelected: (_) => setSheetState(() => selectedTime = t),
              selectedColor: AppColors.primary,
              labelStyle: TextStyle(color: selectedTime == t ? Colors.white : AppColors.textPrimary, fontSize: 13),
            )).toList()),

            const SizedBox(height: 24),
            SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
              onPressed: (selectedDate == null || selectedTime == null) ? null : () async {
                Navigator.pop(ctx);
                await _bookAppointment(selectedDate!, selectedTime!);
              },
              child: const Text('Confirm Booking', style: TextStyle(fontSize: 16)),
            )),
          ]),
        ),
      ),
    );
  }

  Future<void> _bookAppointment(DateTime date, String time) async {
    final dateStr = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final doctorName = 'Dr. ${_doctor!['first_name']} ${_doctor!['last_name']}';
    try {
      final resp = await _api.post('/appointments/book', data: {
        'doctorId': widget.doctorId,
        'appointmentDate': dateStr,
        'startTime': time,
        'appointmentType': 'Consultation',
      });
      if (!mounted) return;
      final id = (resp.data is Map) ? (resp.data['id'] ?? '') : '';
      context.go('/booking-result', extra: {
        'result': BookingResultType.success,
        'confirmationId': id.toString(),
        'doctorName': doctorName,
        'date': dateStr,
        'time': time,
      });
    } catch (e) {
      if (!mounted) return;
      final msg = friendlyError(e, fallback: 'Failed to book appointment. Please try again.');
      final isConflict = msg.toLowerCase().contains('already booked') ||
          msg.toLowerCase().contains('time slot');
      context.go('/booking-result', extra: {
        'result': isConflict ? BookingResultType.slotConflict : BookingResultType.error,
        'errorMessage': msg,
      });
    }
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
        _InfoRow(icon: Icons.timer, label: 'Experience', value: '${d['experience_years'] ?? 0} Years'),
        _InfoRow(icon: Icons.attach_money, label: 'Price', value: '\$${d['consultation_price'] ?? 0}'),
        const SizedBox(height: 24),
        if (d['bio'] != null) ...[
          const Text('About', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(d['bio'], style: TextStyle(color: AppColors.textSecondary, height: 1.5)),
        ],
        const SizedBox(height: 32),
        SizedBox(width: double.infinity, height: 52, child: ElevatedButton(
          onPressed: _showBookingSheet,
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
