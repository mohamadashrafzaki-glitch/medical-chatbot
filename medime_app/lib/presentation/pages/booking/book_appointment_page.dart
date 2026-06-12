import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/data/countries_cities.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/bot_prefill.dart';
import '../../../data/models/doctor_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/booking/booking_bloc.dart';
import '../../widgets/widgets.dart';

class BookAppointmentPage extends StatefulWidget {
  /// Optional specialty to pre-filter on (passed from DoctorBot diagnosis CTA).
  /// Any DoctorBot notes ride separately via the consume-once [BotPrefill]
  /// holder and are taken exactly once by the time-slot page.
  final String? initialSpecialty;
  const BookAppointmentPage({super.key, this.initialSpecialty});

  @override
  State<BookAppointmentPage> createState() => _BookAppointmentPageState();
}

class _BookAppointmentPageState extends State<BookAppointmentPage> {
  @override
  void dispose() {
    // Abandoned bot flow: any unconsumed DoctorBot summary dies with the
    // booking flow that carried it — direct entries always start clean.
    BotPrefill.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => BookingBloc(
        GetIt.I<DoctorRepository>(),
        GetIt.I<UserRepository>(),
      )..add(LoadSpecialties(initialSpecialty: widget.initialSpecialty)),
      child: const _BookAppointmentView(),
    );
  }
}

class _BookAppointmentView extends StatelessWidget {
  const _BookAppointmentView();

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
          BlocBuilder<BookingBloc, BookingState>(
            buildWhen: (_, c) => c is SpecialtiesLoaded || c is BookingLoading,
            builder: (context, state) {
              if (state is SpecialtiesLoaded) {
                return _CityFilterRow(
                  city: state.city,
                  onChangeCity: (city) =>
                      context.read<BookingBloc>().add(ChangeCity(city)),
                );
              }
              return const SizedBox.shrink();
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
                        ...state.doctors.map((d) => _DoctorCard(doctor: d)),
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
// City filter row
// ─────────────────────────────────────────────────────────────────────────────

class _CityFilterRow extends StatelessWidget {
  final String? city;
  final ValueChanged<String> onChangeCity;

  const _CityFilterRow({required this.city, required this.onChangeCity});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: const BoxDecoration(
        color: AppColors.surfaceLight,
        border: Border(bottom: BorderSide(color: AppColors.borderLight)),
      ),
      child: Row(
        children: [
          const Icon(Icons.location_on_outlined, size: 15, color: AppColors.primary),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              (city != null && city!.isNotEmpty) ? city! : 'All locations',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textLight2,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          GestureDetector(
            onTap: () => _showCityPicker(context),
            child: const Text(
              'Change',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCityPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Change Location',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textLight1,
              ),
            ),
            const SizedBox(height: 12),
            Autocomplete<String>(
              optionsBuilder: (textEditingValue) {
                if (textEditingValue.text.isEmpty) return const [];
                final query = textEditingValue.text.toLowerCase();
                return countryCities.values
                    .expand((cities) => cities)
                    .where((city) => city.toLowerCase().contains(query))
                    .take(20)
                    .toList();
              },
              onSelected: (city) {
                Navigator.of(sheetCtx).pop();
                onChangeCity(city);
              },
              fieldViewBuilder: (context, textCtrl, focusNode, onSubmit) => TextField(
                controller: textCtrl,
                focusNode: focusNode,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Type city name…',
                  prefixIcon: Icon(Icons.search, color: AppColors.textLight3),
                ),
                onSubmitted: (_) => onSubmit(),
              ),
              optionsViewBuilder: (context, onSelected, options) => Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(10),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: options.length,
                      itemBuilder: (_, i) {
                        final city = options.elementAt(i);
                        return ListTile(
                          dense: true,
                          title: Text(city, style: const TextStyle(fontSize: 14)),
                          onTap: () => onSelected(city),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                Navigator.of(sheetCtx).pop();
                onChangeCity('');
              },
              child: const Text('All Locations'),
            ),
          ],
        ),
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
      decoration: const BoxDecoration(
        color: AppColors.surfaceLight,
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

  const _DoctorCard({required this.doctor});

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
