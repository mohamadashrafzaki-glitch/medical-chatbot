import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/doctor_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../widgets/widgets.dart';

class DoctorDetailPage extends StatefulWidget {
  final String doctorId;
  const DoctorDetailPage({super.key, required this.doctorId});

  @override
  State<DoctorDetailPage> createState() => _DoctorDetailPageState();
}

class _DoctorDetailPageState extends State<DoctorDetailPage> {
  late final Future<DoctorDto> _doctorFuture;

  @override
  void initState() {
    super.initState();
    _doctorFuture =
        GetIt.I<DoctorRepository>().getDoctorDetail(widget.doctorId);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: FutureBuilder<DoctorDto>(
        future: _doctorFuture,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return Column(
              children: [
                GradientHeader(title: l10n.t('bookAppointment')),
                const Expanded(
                  child: Center(
                    child:
                        CircularProgressIndicator(color: AppColors.primary),
                  ),
                ),
              ],
            );
          }
          if (snap.hasError || !snap.hasData) {
            return Column(
              children: [
                GradientHeader(title: l10n.t('bookAppointment')),
                Expanded(
                  child: Center(
                    child: Text(
                      snap.error?.toString() ?? 'Failed to load doctor.',
                      style:
                          const TextStyle(color: AppColors.textLight3),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            );
          }
          final d = snap.data!;
          return _DoctorDetailBody(doctor: d);
        },
      ),
    );
  }
}

class _DoctorDetailBody extends StatelessWidget {
  final DoctorDto doctor;
  const _DoctorDetailBody({required this.doctor});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        GradientHeader(title: doctor.fullName),
        Expanded(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 40),
            children: [
              // Hero card
              AppCard(
                margin: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                padding: const EdgeInsets.all(20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        gradient: AppColors.gradientPrimary,
                        borderRadius: BorderRadius.circular(36),
                      ),
                      child: const Center(
                        child: Text('👨‍⚕️',
                            style: TextStyle(fontSize: 30)),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doctor.fullName,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textLight1,
                            ),
                          ),
                          if (doctor.specialization != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              doctor.specialization!,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          if (doctor.facilityName != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              doctor.facilityName!,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textLight3,
                              ),
                            ),
                          ],
                          if (doctor.city != null ||
                              doctor.country != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              [doctor.city, doctor.country]
                                  .whereType<String>()
                                  .join(', '),
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textLight3,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Stats row
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Row(
                  children: [
                    if (doctor.experienceYears != null)
                      Expanded(
                        child: _StatCard(
                          label: 'Experience',
                          value:
                              '${doctor.experienceYears} yrs',
                        ),
                      ),
                    if (doctor.experienceYears != null)
                      const SizedBox(width: 12),
                    if (doctor.consultationPrice != null)
                      Expanded(
                        child: _StatCard(
                          label: 'Consultation',
                          value:
                              '\$${doctor.consultationPrice}',
                        ),
                      ),
                  ],
                ),
              ),
              // Bio
              if (doctor.bio != null && doctor.bio!.isNotEmpty)
                AppCard(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ABOUT',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textLight3,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        doctor.bio!,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textLight2,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
              // Education
              if (doctor.education != null && doctor.education!.isNotEmpty)
                AppCard(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'EDUCATION',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textLight3,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        doctor.education!,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textLight2,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
              // Fellowship
              if (doctor.fellowship != null &&
                  doctor.fellowship!.isNotEmpty)
                AppCard(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'FELLOWSHIP',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textLight3,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        doctor.fellowship!,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textLight2,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
              // Book button
              GradientButton(
                label: l10n.t('bookAppointment'),
                onTap: () => context.push('/book/slot', extra: {
                  'doctorId': doctor.id!,
                  'doctorName': doctor.fullName,
                  'specialty': doctor.specialization ?? '',
                }),
                height: 56,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                fontSize: 16,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  const _StatCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textLight3,
            ),
          ),
        ],
      ),
    );
  }
}
