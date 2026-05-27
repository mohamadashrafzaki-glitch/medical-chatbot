import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/error_handler.dart';
import '../../../data/models/doctor_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import 'booking_result_page.dart';

// Design tokens matching ui-proposal-4-screens.html screen 05
const _kPrimary   = Color(0xFF0D9488);
const _kText      = Color(0xFF111827);
const _kText2     = Color(0xFF374151);
const _kText3     = Color(0xFF6B7280);
const _kBorder    = Color(0xFFE2E8F0);
const _kSurface   = Color(0xFFFFFFFF);
const _kBg        = Color(0xFFF0F4F8);
const _kGradBegin = Color(0xFF00C9A7);
const _kGradEnd   = Color(0xFF1A7FFF);
const _kGrad = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [_kGradBegin, _kGradEnd],
);

const _kTimeSlots = [
  '09:00', '10:00', '11:00',
  '14:00', '15:00', '16:00',
];

class DoctorDetailPage extends StatefulWidget {
  final String doctorId;
  const DoctorDetailPage({super.key, required this.doctorId});
  @override State<DoctorDetailPage> createState() => _DoctorDetailPageState();
}

class _DoctorDetailPageState extends State<DoctorDetailPage> {
  final _doctorRepo = getIt<DoctorRepository>();
  final _api = getIt<ApiClient>();
  final _notesController = TextEditingController();

  DoctorDto? _doctor;
  bool _loading = true;

  // Booking state
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  String? _selectedTime;

  // Date strip — show next 5 days starting from today+1
  late final List<DateTime> _dates;

  @override
  void initState() {
    super.initState();
    final base = DateTime.now().add(const Duration(days: 1));
    _dates = List.generate(5, (i) => base.add(Duration(days: i)));
    _load();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      _doctor = await _doctorRepo.getDoctorDetail(widget.doctorId);
    } catch (_) {}
    setState(() => _loading = false);
  }

  Future<void> _confirmBooking() async {
    if (_selectedTime == null) return;
    final dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    final doctorName = 'Dr. ${_doctor!.firstName} ${_doctor!.lastName}';
    try {
      final resp = await _api.post('/appointments/book', data: {
        'doctorId': widget.doctorId,
        'appointmentDate': dateStr,
        'startTime': _selectedTime,
        'appointmentType': 'Consultation',
        if (_notesController.text.trim().isNotEmpty)
          'notes': _notesController.text.trim(),
      });
      if (!mounted) return;
      final id = (resp.data is Map) ? (resp.data['id'] ?? '') : '';
      context.go('/booking-result', extra: {
        'result': BookingResultType.success,
        'confirmationId': id.toString(),
        'doctorName': doctorName,
        'date': dateStr,
        'time': _selectedTime,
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
    if (_loading) {
      return const Scaffold(
        backgroundColor: _kBg,
        body: Center(child: CircularProgressIndicator(color: _kPrimary)),
      );
    }
    if (_doctor == null) {
      return Scaffold(
        backgroundColor: _kBg,
        appBar: AppBar(
          backgroundColor: _kSurface,
          title: const Text('Doctor Details', style: TextStyle(color: _kText)),
          iconTheme: const IconThemeData(color: _kText),
        ),
        body: const Center(child: Text('Doctor not found', style: TextStyle(color: _kText3))),
      );
    }

    final d = _doctor!;
    final canBook = _selectedTime != null;

    return Scaffold(
      backgroundColor: _kBg,
      body: Column(
        children: [
          _GradHeader(onBack: () => context.pop()),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Doctor summary card
                  _DoctorSummaryCard(doctor: d),

                  // Date section
                  const _SectionTitle('Select Date'),
                  _DateStrip(
                    dates: _dates,
                    selected: _selectedDate,
                    onSelect: (dt) => setState(() => _selectedDate = dt),
                  ),

                  // Time section
                  const _SectionTitle('Available Times'),
                  _TimeSlotGrid(
                    slots: _kTimeSlots,
                    selected: _selectedTime,
                    onSelect: (t) => setState(() => _selectedTime = t),
                  ),

                  // Notes field
                  const _SectionTitle('Notes (optional)'),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                    child: Container(
                      decoration: BoxDecoration(
                        color: _kSurface,
                        border: Border.all(color: _kBorder, width: 1.5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextField(
                        controller: _notesController,
                        maxLines: 3,
                        style: const TextStyle(fontSize: 14, color: _kText),
                        decoration: const InputDecoration(
                          hintText: 'Any symptoms or concerns...',
                          hintStyle: TextStyle(fontSize: 14, color: _kText3),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(12),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),

          // Gradient confirm button
          _ConfirmButton(
            enabled: canBook,
            onTap: _confirmBooking,
          ),
        ],
      ),
    );
  }
}

// ── Gradient header ──────────────────────────────────────────────────────────

class _GradHeader extends StatelessWidget {
  final VoidCallback onBack;
  const _GradHeader({required this.onBack});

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
            'Select Time Slot',
            style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

// ── Doctor summary card ──────────────────────────────────────────────────────

class _DoctorSummaryCard extends StatelessWidget {
  final DoctorDto doctor;
  const _DoctorSummaryCard({required this.doctor});

  @override
  Widget build(BuildContext context) {
    final d = doctor;
    final initials =
        '${d.firstName?.isNotEmpty == true ? d.firstName![0] : ''}${d.lastName?.isNotEmpty == true ? d.lastName![0] : ''}';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Color(0x0F000000), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(gradient: _kGrad, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dr. ${d.firstName ?? ''} ${d.lastName ?? ''}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _kText),
              ),
              const SizedBox(height: 2),
              Text(
                d.specialization ?? '',
                style: const TextStyle(fontSize: 13, color: _kText3),
              ),
            ],
          ),
        ],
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _kText),
      ),
    );
  }
}

// ── Date strip ───────────────────────────────────────────────────────────────

class _DateStrip extends StatelessWidget {
  final List<DateTime> dates;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  const _DateStrip({
    required this.dates,
    required this.selected,
    required this.onSelect,
  });

  String _dayLabel(DateTime dt) {
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    return days[dt.weekday - 1];
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        itemCount: dates.length,
        itemBuilder: (_, i) {
          final dt = dates[i];
          final active = _isSameDay(dt, selected);
          return GestureDetector(
            onTap: () => onSelect(dt),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 52,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                gradient: active ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_kGradBegin, _kGradEnd],
                ) : null,
                color: active ? null : _kSurface,
                border: active
                    ? null
                    : Border.all(color: _kBorder, width: 1.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _dayLabel(dt),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: active ? Colors.white.withOpacity(0.8) : _kText3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${dt.day}',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: active ? Colors.white : _kText,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Time slot grid ───────────────────────────────────────────────────────────

class _TimeSlotGrid extends StatelessWidget {
  final List<String> slots;
  final String? selected;
  final ValueChanged<String> onSelect;

  const _TimeSlotGrid({
    required this.slots,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 2.4,
        ),
        itemCount: slots.length,
        itemBuilder: (_, i) {
          final slot = slots[i];
          final active = slot == selected;
          return GestureDetector(
            onTap: () => onSelect(slot),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              decoration: BoxDecoration(
                gradient: active
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [_kGradBegin, _kGradEnd],
                      )
                    : null,
                color: active ? null : _kSurface,
                border: active
                    ? null
                    : Border.all(color: _kBorder, width: 1.5),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Text(
                slot,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : _kText2,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Confirm button ───────────────────────────────────────────────────────────

class _ConfirmButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;

  const _ConfirmButton({required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      color: _kBg,
      padding: EdgeInsets.fromLTRB(20, 12, 20, bottom + 16),
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: AnimatedOpacity(
          opacity: enabled ? 1.0 : 0.5,
          duration: const Duration(milliseconds: 200),
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_kGradBegin, _kGradEnd],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: const Text(
              'Confirm Booking',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
