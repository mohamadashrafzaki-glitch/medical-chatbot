import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/family_member_dto.dart';
import '../../widgets/widgets.dart';

class FamilyMemberDetailPage extends StatelessWidget {
  final bool isSelf;
  final Map<String, dynamic> data;

  const FamilyMemberDetailPage({
    super.key,
    required this.isSelf,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final member = FamilyMemberDto.fromJson(data);
    final name = member.name ?? l10n.t('familyMemberTitle');
    final relation = member.relationship ?? '';
    final dob = member.dateOfBirth ?? '';
    final bloodType = member.bloodType ?? '—';
    final doctor = member.primaryDoctor ?? '—';

    final initials = name.isNotEmpty
        ? name
            .trim()
            .split(' ')
            .map((w) => w[0])
            .take(2)
            .join()
            .toUpperCase()
        : '?';

    final topPad = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: 190 + topPad,
                  decoration: const BoxDecoration(
                      gradient: AppColors.gradientPrimary),
                  padding: EdgeInsets.fromLTRB(
                      20, topPad + 16, 20, 56),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () => context.pop(),
                        child: Row(children: [
                          const Icon(Icons.arrow_back_ios,
                              color: Colors.white, size: 18),
                          const SizedBox(width: 4),
                          Text(l10n.t('familyMemberTitle'),
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                        ]),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  bottom: -40,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF1A7FFF),
                            Color(0xFF0057CC)
                          ],
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                              color: AppColors.blue
                                  .withOpacity(0.3),
                              blurRadius: 16,
                              offset: const Offset(0, 6))
                        ],
                      ),
                      child: Center(
                        child: Text(initials,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 26)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SliverPadding(
            padding:
                const EdgeInsets.fromLTRB(20, 56, 20, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Center(
                  child: Text(name,
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textLight1)),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    [
                      if (relation.isNotEmpty) relation,
                      if (dob.isNotEmpty) 'DOB $dob',
                    ].join(' · '),
                    style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w500),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    _QuickStat(
                        value: bloodType,
                        label: l10n.t('bloodTypeLabel'),
                        valueColor: AppColors.textLight1),
                    const SizedBox(width: 12),
                    _QuickStat(
                        value: doctor.length > 12
                            ? '${doctor.substring(0, 12)}…'
                            : doctor,
                        label: l10n.t('primaryDoctorLabel'),
                        valueColor: AppColors.primary),
                  ],
                ),
                const SizedBox(height: 24),

                // Health data placeholder
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(16),
                    border:
                        Border.all(color: AppColors.borderLight),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2))
                    ],
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.health_and_safety_outlined,
                          color: AppColors.textLight3, size: 40),
                      const SizedBox(height: 12),
                      Text(
                        l10n.t('connectHealthData').replaceAll('{name}', name.split(' ').first),
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textLight2),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.t('healthDataWillAppear'),
                        style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textLight3,
                            height: 1.4),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                Row(
                  children: [
                    Expanded(
                      child: GradientButton(
                        label: l10n.t('bookAppointment'),
                        onTap: () => context.push('/booking'),
                        height: 48,
                        margin: EdgeInsets.zero,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlineButtonWidget(
                        label: l10n.t('viewReports'),
                        onTap: () => context.push('/reports'),
                        height: 48,
                        margin: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickStat extends StatelessWidget {
  final String value;
  final String label;
  final Color valueColor;
  const _QuickStat(
      {required this.value,
      required this.label,
      required this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderLight),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 6,
                offset: const Offset(0, 2))
          ],
        ),
        child: Column(
          children: [
            Text(value,
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: valueColor)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textLight3)),
          ],
        ),
      ),
    );
  }
}
