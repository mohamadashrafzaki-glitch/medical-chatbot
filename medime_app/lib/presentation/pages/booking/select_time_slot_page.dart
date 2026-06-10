import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/bot_prefill.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/booking/booking_bloc.dart';
import '../../widgets/widgets.dart';
import 'booking_result_page.dart';

class SelectTimeSlotPage extends StatefulWidget {
  final String doctorId;
  final String doctorName;
  final String specialty;

  /// When set, this page reschedules an existing appointment instead of
  /// booking a new one. Drives the header title and the submit path.
  final String? rescheduleAppointmentId;

  const SelectTimeSlotPage({
    super.key,
    required this.doctorId,
    required this.doctorName,
    required this.specialty,
    this.rescheduleAppointmentId,
  });

  @override
  State<SelectTimeSlotPage> createState() => _SelectTimeSlotPageState();
}

class _SelectTimeSlotPageState extends State<SelectTimeSlotPage> {
  late final List<DateTime> _dates;
  late int _selectedDateIndex;
  late final TextEditingController _notesController;
  String? _botSessionId;

  String get _selectedDateStr =>
      DateFormat('yyyy-MM-dd').format(_dates[_selectedDateIndex]);

  @override
  void initState() {
    super.initState();
    // Consume-once: BotPrefill.take() clears the DoctorBot context as it is
    // read, so no later booking flow can ever receive it again. Always taken
    // (burning any pending value), but only seeded for new bookings —
    // reschedules never show bot notes.
    final prefill = BotPrefill.take();
    _botSessionId = prefill.sessionId;
    _notesController = TextEditingController(
      text: widget.rescheduleAppointmentId == null ? (prefill.notes ?? '') : '',
    );
    final now = DateTime.now();
    _dates = List.generate(7, (i) => now.add(Duration(days: i)));
    _selectedDateIndex = 0;
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  String _formatDisplayDate(DateTime dt) {
    return DateFormat('EEE d MMM').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => BookingBloc(
        GetIt.I<DoctorRepository>(),
        GetIt.I<UserRepository>(),
        rescheduleAppointmentId: widget.rescheduleAppointmentId,
      )..add(LoadAvailability(
          doctorId: widget.doctorId,
          date: _selectedDateStr,
        )),
      child: BlocListener<BookingBloc, BookingState>(
        listener: (context, state) {
          if (state is BookingSuccess) {
            final apt = state.appointment;
            context.go('/booking-result', extra: {
              'result': BookingResultType.success,
              'confirmationId': apt.id ?? '',
              'doctorName': widget.doctorName,
              'date': _formatDisplayDate(_dates[_selectedDateIndex]),
              'time': apt.startTime ?? '',
              'errorMessage': null,
            });
          } else if (state is BookingConflict) {
            context.go('/booking-result', extra: {
              'result': BookingResultType.conflict,
              'confirmationId': null,
              'doctorName': widget.doctorName,
              'date': _formatDisplayDate(_dates[_selectedDateIndex]),
              'time': null,
              'errorMessage': 'This slot is already booked.',
            });
          } else if (state is BookingError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message)),
            );
          }
        },
        child: Builder(
          builder: (context) => _buildBody(context),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Stack(
        children: [
          Column(
            children: [
              GradientHeader(
                title: widget.rescheduleAppointmentId != null
                    ? l10n.t('reschedule')
                    : l10n.t('bookAppointment'),
                leading: GestureDetector(
                  onTap: () => context.canPop()
                      ? context.pop()
                      : context.go('/booking'),
                  child: Text(
                    l10n.t('back'),
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 100),
                  children: [
                    const SizedBox(height: 16),
                    // Doctor summary card
                    AppCard(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: AppColors.gradientPrimary,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: const Center(
                              child: Text('👨‍⚕️',
                                  style: TextStyle(fontSize: 20)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.doctorName,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textLight1,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                widget.specialty,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textLight3,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Select Date
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                      child: Text(
                        'Select Date',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textLight1,
                        ),
                      ),
                    ),
                    _DateRow(
                      dates: _dates,
                      selectedIndex: _selectedDateIndex,
                      onSelect: (i) {
                        setState(() => _selectedDateIndex = i);
                        final newDate = DateFormat('yyyy-MM-dd')
                            .format(_dates[i]);
                        context.read<BookingBloc>().add(
                              LoadAvailability(
                                doctorId: widget.doctorId,
                                date: newDate,
                              ),
                            );
                      },
                    ),
                    const SizedBox(height: 20),
                    // Available Times
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: Text(
                        'Available Times',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textLight1,
                        ),
                      ),
                    ),
                    BlocBuilder<BookingBloc, BookingState>(
                      builder: (context, state) {
                        if (state is BookingLoading ||
                            state is BookingSubmitting) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: CircularProgressIndicator(
                                  color: AppColors.primary),
                            ),
                          );
                        }
                        if (state is AvailabilityLoaded) {
                          if (state.slots.isEmpty) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 24),
                              child: Center(
                                child: Text(
                                  'No availability for this date.',
                                  style:
                                      TextStyle(color: AppColors.textLight3),
                                ),
                              ),
                            );
                          }
                          return Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16),
                            child: GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                                childAspectRatio: 2.4,
                              ),
                              itemCount: state.slots.length,
                              itemBuilder: (_, i) {
                                final slot = state.slots[i];
                                final isSelected =
                                    state.selectedSlot == slot;
                                return GestureDetector(
                                  onTap: () => context
                                      .read<BookingBloc>()
                                      .add(SelectTimeSlot(slot)),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: isSelected
                                          ? AppColors.gradientPrimary
                                          : null,
                                      color: isSelected
                                          ? null
                                          : AppColors.surfaceLight,
                                      borderRadius:
                                          BorderRadius.circular(12),
                                      border: isSelected
                                          ? null
                                          : Border.all(
                                              color: AppColors.borderLight),
                                    ),
                                    child: Center(
                                      child: Text(
                                        slot,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: isSelected
                                              ? Colors.white
                                              : AppColors.textLight2,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                    const SizedBox(height: 20),
                    // Notes
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Notes (optional)',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textLight2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _notesController,
                            maxLines: 3,
                            style: const TextStyle(
                                fontSize: 15, color: AppColors.textLight1),
                            decoration: InputDecoration(
                              hintText: 'Any symptoms or concerns...',
                              hintStyle: const TextStyle(
                                  fontSize: 15, color: AppColors.textLight3),
                              filled: true,
                              fillColor: AppColors.surfaceLight,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                    color: AppColors.borderLight, width: 1.5),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                    color: AppColors.borderLight, width: 1.5),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                    color: AppColors.primary, width: 2),
                              ),
                              contentPadding: const EdgeInsets.all(14),
                              constraints:
                                  const BoxConstraints(minHeight: 64),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Confirm button pinned to bottom
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              color: AppColors.bgLight,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: BlocBuilder<BookingBloc, BookingState>(
                builder: (context, state) {
                  final l10n = AppLocalizations.of(context);
                  final hasSlot = state is AvailabilityLoaded &&
                      state.selectedSlot != null;
                  final isSubmitting = state is BookingSubmitting;
                  return GradientButton(
                    label: isSubmitting ? l10n.t('bookNow') : l10n.t('confirm'),
                    onTap: hasSlot && !isSubmitting
                        ? () => context.read<BookingBloc>().add(
                              SubmitBooking(
                                notes: _notesController.text,
                                chatSessionId: _botSessionId,
                              ),
                            )
                        : null,
                    height: 56,
                    margin: EdgeInsets.zero,
                    fontSize: 16,
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Date row
// ─────────────────────────────────────────────────────────────────────────────

class _DateRow extends StatelessWidget {
  final List<DateTime> dates;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const _DateRow({
    required this.dates,
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior:
          ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: List.generate(dates.length, (i) {
            final dt = dates[i];
            final isSelected = i == selectedIndex;
            final dayStr =
                DateFormat('EEE').format(dt).toUpperCase();
            final dateStr = DateFormat('d').format(dt);
            return GestureDetector(
              onTap: () => onSelect(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                margin: const EdgeInsets.only(right: 8),
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  gradient: isSelected ? AppColors.gradientPrimary : null,
                  color: isSelected ? null : AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(12),
                  border: isSelected
                      ? null
                      : Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      dayStr,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? Colors.white70
                            : AppColors.textLight3,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dateStr,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color:
                            isSelected ? Colors.white : AppColors.textLight1,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
