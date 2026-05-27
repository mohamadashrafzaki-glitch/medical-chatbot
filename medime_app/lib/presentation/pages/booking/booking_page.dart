import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/color_extensions.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/models/doctor_dto.dart';
import '../../../data/repositories/auth_repository.dart';

// Design tokens matching ui-proposal-4-screens.html
const _kPrimary  = Color(0xFF0D9488);
const _kText     = Color(0xFF111827);
const _kText2    = Color(0xFF374151);
const _kText3    = Color(0xFF6B7280);
const _kBorder   = Color(0xFFE2E8F0);
const _kSurface  = Color(0xFFFFFFFF);
const _kBg       = Color(0xFFF0F4F8);
const _kGradBegin = Color(0xFF00C9A7);
const _kGradEnd   = Color(0xFF1A7FFF);
const _kGrad = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [_kGradBegin, _kGradEnd],
);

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
  void initState() {
    super.initState();
    _loadSpecialties();
  }

  Future<void> _loadSpecialties() async {
    try {
      _specialties = await _doctorRepo.getSpecialties();
      if (_specialties.isNotEmpty) {
        _selectedSpecialty = _specialties.first;
        await _searchDoctors();
      }
    } catch (_) {}
    setState(() => _loading = false);
  }

  Future<void> _searchDoctors() async {
    setState(() => _loading = true);
    try {
      _doctors = await _doctorRepo.searchDoctors(specialty: _selectedSpecialty);
    } catch (_) {
      _doctors = [];
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: Column(
        children: [
          _GradientHeader(onBack: () => context.pop()),
          _SpecialtyChipRow(
            specialties: _specialties,
            selected: _selectedSpecialty,
            onSelect: (s) {
              _selectedSpecialty = s;
              _searchDoctors();
            },
          ),
          const _SectionTitle('Available Doctors'),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _kPrimary))
                : _doctors.isEmpty
                    ? const Center(
                        child: Text(
                          'No doctors found',
                          style: TextStyle(color: _kText3, fontSize: 15),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 16),
                        itemCount: _doctors.length,
                        itemBuilder: (_, i) => _DoctorCard(
                          doctor: _doctors[i],
                          onBook: () => context.go('/doctor/${_doctors[i].id}'),
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

// ── Gradient header ──────────────────────────────────────────────────────────

class _GradientHeader extends StatelessWidget {
  final VoidCallback onBack;
  const _GradientHeader({required this.onBack});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(gradient: _kGrad),
      padding: EdgeInsets.fromLTRB(20, top + 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: onBack,
            child: const Text(
              '← Back',
              style: TextStyle(color: Color(0xCCFFFFFF), fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Book Appointment',
            style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          const Text(
            'Choose a specialty',
            style: TextStyle(color: Color(0xCCFFFFFF), fontSize: 14),
          ),
        ],
      ),
    );
  }
}

// ── Specialty chip row ───────────────────────────────────────────────────────

class _SpecialtyChipRow extends StatelessWidget {
  final List<String> specialties;
  final String? selected;
  final ValueChanged<String> onSelect;

  const _SpecialtyChipRow({
    required this.specialties,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (specialties.isEmpty) return const SizedBox.shrink();
    return Container(
      color: _kSurface,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: specialties
              .map((s) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _SpecialtyChip(
                      label: s,
                      active: s == selected,
                      onTap: () => onSelect(s),
                    ),
                  ))
              .toList(),
        ),
      ),
    );
  }
}

class _SpecialtyChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _SpecialtyChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? _kPrimary : _kSurface,
          border: Border.all(
            color: active ? _kPrimary : _kBorder,
            width: 1.5,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : _kText2,
          ),
        ),
      ),
    );
  }
}

// ── Section title ────────────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _kBg,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: _kText,
        ),
      ),
    );
  }
}

// ── Doctor card ──────────────────────────────────────────────────────────────

class _DoctorCard extends StatelessWidget {
  final DoctorDto doctor;
  final VoidCallback onBook;

  const _DoctorCard({required this.doctor, required this.onBook});

  @override
  Widget build(BuildContext context) {
    final d = doctor;
    final initials =
        '${d.firstName?.isNotEmpty == true ? d.firstName![0] : ''}${d.lastName?.isNotEmpty == true ? d.lastName![0] : ''}';
    final rating = 4.8;
    final nextAvail = d.isAvailableToday == true ? 'Today' : 'Tomorrow';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Color(0x0F000000), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              gradient: _kGrad,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dr. ${d.firstName ?? ''} ${d.lastName ?? ''}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _kText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${d.specialization ?? ''} · ${d.experienceYears ?? 0} yrs exp',
                  style: const TextStyle(fontSize: 13, color: _kText3),
                ),
                const SizedBox(height: 8),
                Text(
                  '⭐ $rating · Next: $nextAvail',
                  style: const TextStyle(fontSize: 13, color: _kText2),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Book button
          GestureDetector(
            onTap: onBook,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_kGradBegin, _kGradEnd],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Book',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
