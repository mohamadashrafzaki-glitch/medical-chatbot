import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/models/doctor_dto.dart';
import '../../../data/repositories/auth_repository.dart';

class BookingPage extends StatefulWidget {
  const BookingPage({super.key});
  @override State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  final _doctorRepo = getIt<DoctorRepository>();
  List<String> _specialties = [];
  List<DoctorDto> _doctors = [];
  String? _selectedSpecialty;
  bool _loading = true;

  @override
  void initState() { super.initState(); _loadSpecialties(); }

  Future<void> _loadSpecialties() async {
    try {
      _specialties = await _doctorRepo.getSpecialties();
      if (_specialties.isNotEmpty) { _selectedSpecialty = _specialties.first; await _searchDoctors(); }
    } catch (_) {}
    setState(() => _loading = false);
  }

  Future<void> _searchDoctors() async {
    setState(() => _loading = true);
    try { _doctors = await _doctorRepo.searchDoctors(specialty: _selectedSpecialty); } catch (_) { _doctors = []; }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Schedule Doctor')),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(16), child: Column(children: [
          DropdownButtonFormField<String>(
            value: _selectedSpecialty, decoration: const InputDecoration(labelText: 'Specialty', prefixIcon: Icon(Icons.search)),
            items: _specialties.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
            onChanged: (v) { _selectedSpecialty = v; _searchDoctors(); },
          ),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: ElevatedButton.icon(
            onPressed: _searchDoctors, icon: const Icon(Icons.search), label: const Text('Find Doctors'))),
        ])),
        Expanded(child: _loading ? const Center(child: CircularProgressIndicator())
          : _doctors.isEmpty ? const Center(child: Text('No doctors found'))
          : ListView.builder(padding: const EdgeInsets.symmetric(horizontal: 16), itemCount: _doctors.length,
            itemBuilder: (_, i) {
              final d = _doctors[i];
              return Container(
                margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)]),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    CircleAvatar(radius: 24, backgroundColor: AppColors.primary,
                      child: Text('${d.firstName?[0] ?? ''}${d.lastName?[0] ?? ''}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Dr. ${d.firstName} ${d.lastName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      Text(d.specialization ?? '', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                      Text(d.facilityName ?? '', style: TextStyle(fontSize: 12, color: AppColors.textLight)),
                    ])),
                    Column(children: [
                      Text('\$${d.consultationPrice}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primary)),
                      if (d.isAvailableToday == true) Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.success.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                        child: Text('Available', style: TextStyle(fontSize: 10, color: AppColors.success, fontWeight: FontWeight.w600))),
                    ]),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: OutlinedButton(onPressed: () => context.go('/doctor/${d.id}'), child: const Text('View Details'))),
                    const SizedBox(width: 8),
                    Expanded(child: ElevatedButton(onPressed: () => context.go('/doctor/${d.id}'), child: const Text('Book'))),
                  ]),
                ]),
              );
            }),
        ),
      ]),
    );
  }
}
