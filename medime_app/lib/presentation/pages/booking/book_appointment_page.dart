import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/doctor_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/booking/booking_bloc.dart';
import '../../widgets/widgets.dart';

class BookAppointmentPage extends StatelessWidget {
  /// Optional specialty to pre-filter on (passed from DoctorBot diagnosis CTA).
  final String? initialSpecialty;

  /// Optional notes to pre-fill the booking Notes field with (DoctorBot triage
  /// summary). Threaded onward to the time-slot page.
  final String? prefillNotes;
  const BookAppointmentPage({super.key, this.initialSpecialty, this.prefillNotes});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => BookingBloc(
        GetIt.I<DoctorRepository>(),
        GetIt.I<UserRepository>(),
      )..add(LoadSpecialties(initialSpecialty: initialSpecialty)),
      child: _BookAppointmentView(prefillNotes: prefillNotes),
    );
  }
}

class _BookAppointmentView extends StatelessWidget {
  final String? prefillNotes;
  const _BookAppointmentView({this.prefillNotes});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Column(
        children: [
          GradientHeader(
            title: l10n.t('bookAppointment'),
            subtitle: l10n.t('scheduleDoctor'),
          ),
          BlocBuilder<BookingBloc, BookingState>(
            builder: (context, state) {
              if (state is SpecialtiesLoaded) {
                return _SpecialtyRow(
                  specialties: ['All', ...state.specialties],
                  selected: state.selectedSpecialty,
                  onSelect: (s) {
                    final bloc = context.read<BookingBloc>();
                    if (s == 'All') {
                      bloc.add(SearchDoctors());
                    } else {
                      bloc.add(SearchDoctors(specialty: s));
                    }
                  },
                );
              }
              return const SizedBox(height: 56);
            },
          ),
          Expanded(
            child: BlocBuilder<BookingBloc, BookingState>(
              builder: (context, state) {
                if (state is BookingLoading) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }
                if (state is BookingError) {
                  return AppErrorView(
                    message: state.message,
                    onRetry: () => context.read<BookingBloc>().add(LoadSpecialties()),
                  );
                }
                if (state is SpecialtiesLoaded) {
                  return ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.only(top: 20, bottom: 32),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Text(
                          l10n.t('findDoctors'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textLight1,
                          ),
                        ),
                      ),
                      if (state.doctors.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
                          child: Center(
                            child: Text(
                              'No doctors found for this specialty.',
                              style: const TextStyle(color: AppColors.textLight3),
                            ),
                          ),
                        )
                      else
                        ...state.doctors.map((d) => _DoctorCard(doctor: d, prefillNotes: prefillNotes)),
                    ],
                  );
                }
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Specialty row
// ─────────────────────────────────────────────────────────────────────────────

class _SpecialtyRow extends StatelessWidget {
  final List<String> specialties;
  final String? selected;
  final ValueChanged<String> onSelect;

  const _SpecialtyRow({
    required this.specialties,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceLight,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderLight)),
      ),
      height: 56,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          itemCount: specialties.length,
          itemBuilder: (_, i) {
            final s = specialties[i];
            final isActive = s == 'All' ? selected == null : selected == s;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SpecialtyChip(
                label: s,
                active: isActive,
                onTap: () => onSelect(s),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Doctor card
// ─────────────────────────────────────────────────────────────────────────────

class _DoctorCard extends StatelessWidget {
  final DoctorDto doctor;
  final String? prefillNotes;

  const _DoctorCard({required this.doctor, this.prefillNotes});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final price = doctor.consultationPrice != null
        ? '\$${doctor.consultationPrice}'
        : '';
    final facility = doctor.facilityName ?? '';
    final subtitle = [doctor.specialization ?? 'Specialty', facility]
        .where((s) => s.isNotEmpty)
        .join(' · ');

    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: AppColors.gradientPrimary,
              borderRadius: BorderRadius.circular(28),
            ),
            child: const Center(
              child: Text('👨‍⚕️', style: TextStyle(fontSize: 24)),
            ),
          ),
          const SizedBox(width: 12),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doctor.fullName,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textLight1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textLight3,
                  ),
                ),
                if (price.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    price,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textLight2,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Book button
          GestureDetector(
            onTap: doctor.id == null ? null : () => context.push('/book/slot', extra: {
              'doctorId': doctor.id!,
              'doctorName': doctor.fullName,
              'specialty': doctor.specialization ?? '',
              'notes': prefillNotes,
            }),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: AppColors.gradientPrimary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                l10n.t('bookNow'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
