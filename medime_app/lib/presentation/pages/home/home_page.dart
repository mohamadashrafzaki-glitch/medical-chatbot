import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:url_launcher/url_launcher.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/medication_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/home/home_bloc.dart';
import '../../widgets/widgets.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => HomeBloc(
        GetIt.I<UserRepository>(),
        GetIt.I<MedicationRepository>(),
      )..add(LoadHome()),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatefulWidget {
  const _HomeView();

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
  void _showEmergencyDialog() {
    final l10n = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          l10n.t('emergencySOSTitle'),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.danger),
        ),
        content: Text(
          l10n.t('emergencySOSContent'),
          style: const TextStyle(fontSize: 14, color: AppColors.textLight2, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.t('cancel'), style: const TextStyle(color: AppColors.textLight3)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final uri = Uri(scheme: 'tel', path: '911');
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri);
              }
            },
            child: Text(l10n.t('call911'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Column(
        children: [
          _HomeHeader(),
          Expanded(
            child: BlocBuilder<HomeBloc, HomeState>(
              builder: (context, state) {
                if (state is HomeError) {
                  return ErrorState(
                    message: state.message,
                    onRetry: () => context.read<HomeBloc>().add(LoadHome()),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    context.read<HomeBloc>().add(LoadHome());
                    await context.read<HomeBloc>().stream
                        .firstWhere((s) => s is! HomeLoading);
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(top: 8, bottom: 32),
                    children: [
                    // Medication reminder
                    _buildMedCard(state),

                    // DoctorBot card
                    AppCard(
                      variant: AppCardVariant.gradient,
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 40, height: 40,
                                decoration: BoxDecoration(
                                  color: Colors.white24,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Center(
                                  child: Text('🤖', style: TextStyle(fontSize: 20)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppLocalizations.of(context).t('doctorBot'),
                                    style: const TextStyle(
                                      fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white,
                                    ),
                                  ),
                                  Text(
                                    AppLocalizations.of(context).t('aiHealthAssistant'),
                                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            AppLocalizations.of(context).t('doctorBotHomeDesc'),
                            style: const TextStyle(fontSize: 14, color: Color(0xE6FFFFFF), height: 1.5),
                          ),
                          const SizedBox(height: 12),
                          GestureDetector(
                            onTap: () => context.push('/chatbot'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                              decoration: BoxDecoration(
                                color: Colors.white24,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${AppLocalizations.of(context).t('askDoctorBotBtn')} ${Directionality.of(context) == TextDirection.rtl ? '←' : '→'}',
                                style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 2x2 action grid
                    Builder(builder: (context) {
                      final l10n = AppLocalizations.of(context);
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 1.2,
                          children: [
                            _ActionGridCard(
                              emoji: '📅',
                              label: l10n.t('bookAppointment'),
                              onTap: () => context.push('/booking'),
                            ),
                            _ActionGridCard(
                              emoji: '📋',
                              label: l10n.t('myAppointments'),
                              onTap: () => context.push('/appointments'),
                            ),
                            _ActionGridCard(
                              emoji: '🕐',
                              label: l10n.t('medicalHistoryFull'),
                              onTap: () => context.push('/medical-history'),
                            ),
                            _ActionGridCard(
                              emoji: '💊',
                              label: l10n.t('myMedications'),
                              onTap: () => context.go('/medications'),
                            ),
                            _ActionGridCard(
                              emoji: '👨‍👩‍👧',
                              label: l10n.t('familyCare'),
                              onTap: () => context.push('/family'),
                            ),
                            _ActionGridCard(
                              emoji: '📝',
                              label: l10n.t('mySummary'),
                              onTap: () => context.push('/summary'),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 12),

                    // Next appointment card
                    _buildNextAppointmentCard(context, state),

                    // Emergency SOS
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                      child: DangerButton(
                        label: AppLocalizations.of(context).t('emergencySOSBtn'),
                        onTap: _showEmergencyDialog,
                      ),
                    ),
                  ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMedCard(HomeState state) {
    if (state is HomeLoading) {
      return AppCard(
        variant: AppCardVariant.warn,
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        padding: const EdgeInsets.all(14),
        child: const SizedBox(
          height: 40,
          child: Center(
            child: SizedBox(
              width: 20, height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFF59E0B)),
            ),
          ),
        ),
      );
    }

    MedicationDto? med;
    if (state is HomeLoaded && state.pendingMeds.isNotEmpty) {
      med = state.pendingMeds.first;
    }
    if (med == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final label = '${med.name ?? 'Medication'}${med.dosage != null ? ' ${med.dosage}' : ''} — ${l10n.t('take')}';

    return AppCard(
      variant: AppCardVariant.warn,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('💊', style: TextStyle(fontSize: 24)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).t('medicationReminder'),
                  style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700,
                    color: Color(0xFF78350F),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: const TextStyle(fontSize: 14, color: Color(0xFF92400E)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => context.go('/medications'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                AppLocalizations.of(context).t('take'),
                style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Renders an appointment date human-readable (e.g. "Sun, Jun 7, 2026").
  // Accepts ISO 8601 (`2026-06-07T00:00:00.000Z`) or bare `YYYY-MM-DD`.
  // Falls back to the raw string when null/empty or unparseable.
  String _formatAppointmentDate(String raw) {
    if (raw.isEmpty) return raw;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    return DateFormat('EEE, MMM d, yyyy').format(parsed);
  }

  Widget _buildNextAppointmentCard(BuildContext context, HomeState state) {
    if (state is HomeLoading) {
      return AppCard(
        variant: AppCardVariant.gradient,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(16),
        child: const SizedBox(
          height: 80,
          child: Center(child: CircularProgressIndicator(color: Colors.white)),
        ),
      );
    }

    if (state is HomeLoaded && state.nextAppointment != null) {
      final apt = state.nextAppointment!;
      final doctorName = apt.doctorFirst != null
          ? 'Dr. ${apt.doctorFirst} ${apt.doctorLast ?? ''}'.trim()
          : 'Doctor';
      final specialty = apt.specialization ?? '';
      final dateStr = _formatAppointmentDate(apt.appointmentDate ?? '');
      final timeStr = apt.startTime ?? '';
      final dateLine = '📅  $dateStr${timeStr.isNotEmpty ? ' · $timeStr' : ''}';

      return AppCard(
        variant: AppCardVariant.gradient,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0x33FFFFFF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                AppLocalizations.of(context).t('nextAppointment').toUpperCase(),
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xCCFFFFFF)),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              doctorName,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white),
            ),
            const SizedBox(height: 2),
            Text(
              specialty,
              style: const TextStyle(fontSize: 13, color: Colors.white70),
            ),
            const SizedBox(height: 8),
            Text(
              dateLine,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
            ),
            const SizedBox(height: 14),
            GestureDetector(
              onTap: () => context.push('/appointments'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  AppLocalizations.of(context).t('viewDetails'),
                  style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // No upcoming appointment
    return AppCard(
      variant: AppCardVariant.gradient,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0x33FFFFFF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              AppLocalizations.of(context).t('nextAppointment').toUpperCase(),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xCCFFFFFF)),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context).t('noUpcomingAppointments'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            AppLocalizations.of(context).t('bookOneToGetStarted'),
            style: const TextStyle(fontSize: 13, color: Colors.white70),
          ),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () => context.push('/booking'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                AppLocalizations.of(context).t('bookNow'),
                style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Home header ───────────────────────────────────────────────────────────────
class _HomeHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final authState = GetIt.I<AuthBloc>().state;
    String greeting = 'Hello';
    if (authState is Authenticated) {
      final first = authState.user.firstName;
      greeting = 'Hello, ${first != null && first.isNotEmpty ? first : 'there'}';
    }

    return Container(
      decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 16,
        20,
        20,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const EkgLogo(width: 24, height: 19, color: Colors.white),
                    const SizedBox(width: 6),
                    RichText(
                      text: const TextSpan(
                        text: 'Medi',
                        style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white,
                        ),
                        children: [
                          TextSpan(
                            text: 'Me',
                            style: TextStyle(color: Color(0xFFA5F3FC)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  AppLocalizations.of(context).t('goodMorning'),
                  style: const TextStyle(fontSize: 14, color: Colors.white70),
                ),
                const SizedBox(height: 2),
                Text(
                  '$greeting 👋',
                  style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.notifications_outlined, color: Colors.white, size: 26),
            tooltip: AppLocalizations.of(context).t('notifications'),
            onPressed: () => context.push('/notifications'),
          ),
          const SizedBox(width: 4),
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Center(
              child: Text('👤', style: TextStyle(fontSize: 22)),
            ),
          ),
        ],
      ),
    );
  }
}

// ── 2x2 grid card ─────────────────────────────────────────────────────────────
class _ActionGridCard extends StatelessWidget {
  final String emoji;
  final String label;
  final VoidCallback onTap;

  const _ActionGridCard({
    required this.emoji,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 28)),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textLight1,
            ),
          ),
        ],
      ),
    );
  }
}
