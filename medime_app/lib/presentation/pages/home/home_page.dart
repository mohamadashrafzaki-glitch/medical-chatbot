import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/locale/locale_bloc.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return BlocBuilder<AuthBloc, AuthState>(builder: (context, state) {
      final userName = state is Authenticated ? '${state.user['firstName'] ?? 'User'}' : 'User';
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ── Header ──
          Row(children: [
            CircleAvatar(radius: 22, backgroundColor: AppColors.success,
              child: Text(userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700))),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.t('welcomeBack'), style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              Text(userName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            ])),
            // Notification bell
            GestureDetector(
              onTap: () => context.go('/notifications'),
              child: Stack(children: [
                Container(padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.background, shape: BoxShape.circle),
                  child: const Icon(Icons.notifications_outlined, size: 22)),
                Positioned(right: 6, top: 6, child: Container(width: 8, height: 8,
                  decoration: const BoxDecoration(color: AppColors.error, shape: BoxShape.circle))),
              ]),
            ),
            const SizedBox(width: 8),
            // Language toggle
            GestureDetector(
              onTap: () => context.read<LocaleBloc>().toggleLocale(),
              child: Container(padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: AppColors.background, shape: BoxShape.circle),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.language, size: 18),
                  const SizedBox(width: 2),
                  Text(Localizations.localeOf(context).languageCode == 'en' ? 'AR' : 'EN',
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 20),

          // ── Latest Alert ──
          Row(children: [
            Icon(Icons.bolt, color: AppColors.error, size: 20),
            const SizedBox(width: 4),
            Text(l.t('latestAlert'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => context.go('/medications'),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Icon(Icons.warning_amber_rounded, color: AppColors.error),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('New Prescription Refill Due Today', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  Text('Tap to manage refill.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ])),
              ]),
            ),
          ),
          const SizedBox(height: 20),

          // ── Next Appointment ──
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.medical_services_outlined, color: AppColors.secondary, size: 20),
                const SizedBox(width: 8),
                Text(l.t('nextAppointment'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 12),
              const Text('Cardiology Checkup', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              Text('10:00 AM, Fri, Dec 6', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: OutlinedButton(
                onPressed: () => context.go('/schedule'),
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.primary,
                  side: BorderSide(color: AppColors.primary.withOpacity(0.3))),
                child: Text(l.t('viewFullSchedule')),
              )),
            ]),
          ),
          const SizedBox(height: 24),

          // ── Action Grid ──
          GridView.count(
            crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.3,
            children: [
              _ActionCard(label: l.t('mySchedule'), desc: l.t('myScheduleDesc'),
                icon: Icons.calendar_month, color: AppColors.cardPurple, onTap: () => context.go('/schedule')),
              _ActionCard(label: l.t('bookMe'), desc: l.t('bookMeDesc'),
                icon: Icons.medical_services, color: AppColors.cardTeal, onTap: () => context.go('/booking')),
              _ActionCard(label: l.t('myMedication'), desc: l.t('myMedicationDesc'),
                icon: Icons.medication, color: AppColors.cardCyan, onTap: () => context.go('/medications')),
              _ActionCard(label: l.t('myReports'), desc: l.t('myReportsDesc'),
                icon: Icons.assignment, color: AppColors.cardIndigo, onTap: () => context.go('/reports')),
              _ActionCard(label: l.t('familyCare'), desc: l.t('familyCareDesc'),
                icon: Icons.people, color: AppColors.cardOrange, onTap: () => context.go('/family')),
              _ActionCard(label: l.t('doctorBot'), desc: l.t('doctorBotDesc'),
                icon: Icons.smart_toy, color: AppColors.cardPink, onTap: () => context.go('/chatbot')),
              _ActionCard(label: l.t('mySummary'), desc: l.t('mySummaryDesc'),
                icon: Icons.summarize, color: AppColors.cardRose, onTap: () => context.go('/summary')),
            ],
          ),
        ]),
      );
    });
  }
}

class _ActionCard extends StatelessWidget {
  final String label, desc;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({required this.label, required this.desc, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: color.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Icon(icon, color: Colors.white.withOpacity(0.9), size: 28),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(desc, style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 11), maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        ]),
      ),
    );
  }
}
