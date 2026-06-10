import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/lifestyle/lifestyle_onboarding_cubit.dart';

const _teal = Color(0xFF0D9488);

class LifestyleOnboardingPage extends StatelessWidget {
  const LifestyleOnboardingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LifestyleOnboardingCubit(getIt<LifestyleRepository>()),
      child: const _LifestyleOnboardingView(),
    );
  }
}

class _LifestyleOnboardingView extends StatelessWidget {
  const _LifestyleOnboardingView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('lifestyleRhythmTitle'))),
      body: BlocConsumer<LifestyleOnboardingCubit, LifestyleOnboardingState>(
        listener: (context, state) {
          if (state.status == FormStatus.success) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(l10n.t('rhythmSaved'))),
            );
            if (context.canPop()) context.pop(); else context.go('/');
          } else if (state.status == FormStatus.failure && state.error != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.error!)),
            );
          }
        },
        builder: (context, state) {
          final cubit = context.read<LifestyleOnboardingCubit>();
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _MedicalDisclaimerBanner(),
                const SizedBox(height: 16),
                Text(
                  l10n.t('lifestyleIntroText'),
                  style: const TextStyle(fontSize: 14, color: Color(0xFF374151)),
                ),
                const SizedBox(height: 16),
                _TimePickerTile(label: l10n.t('wakeUpTime'), value: state.wake, onPick: cubit.setWake),
                _TimePickerTile(label: l10n.t('breakfast'), value: state.breakfast, onPick: cubit.setBreakfast),
                _TimePickerTile(label: l10n.t('lunch'), value: state.lunch, onPick: cubit.setLunch),
                _TimePickerTile(label: l10n.t('dinner'), value: state.dinner, onPick: cubit.setDinner),
                _TimePickerTile(label: l10n.t('bedtime'), value: state.bedtime, onPick: cubit.setBedtime),
                const SizedBox(height: 8),
                Text(
                  l10n.t('takeMedsBeforeMeals').replaceAll('{min}', '${state.mealOffsetMinutes}'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Slider(
                  value: state.mealOffsetMinutes.toDouble(),
                  min: 0, max: 60, divisions: 12,
                  activeColor: _teal,
                  label: '${state.mealOffsetMinutes} min',
                  onChanged: (v) => cubit.setMealOffset(v.round()),
                ),
                if (state.allSet && !state.isValid)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      l10n.t('timesOutOfOrder'),
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _teal,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: state.status == FormStatus.valid ? cubit.submit : null,
                  child: state.status == FormStatus.submitting
                      ? const SizedBox(
                          height: 20, width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(l10n.t('saveMyRhythm')),
                ),
                const SizedBox(height: 20),
                const _BrandingFooter(),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TimePickerTile extends StatelessWidget {
  final String label;
  final TimeOfDay? value;
  final ValueChanged<TimeOfDay> onPick;
  const _TimePickerTile({required this.label, required this.value, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        title: Text(label),
        trailing: Text(
          value == null ? l10n.t('setTime') : value!.format(context),
          style: const TextStyle(color: _teal, fontWeight: FontWeight.w600),
        ),
        onTap: () async {
          final picked = await showTimePicker(
            context: context,
            initialTime: value ?? const TimeOfDay(hour: 8, minute: 0),
          );
          if (picked != null) onPick(picked);
        },
      ),
    );
  }
}

/// MANDATORY medical disclaimer — prominent, non-dismissible on this screen.
class _MedicalDisclaimerBanner extends StatelessWidget {
  const _MedicalDisclaimerBanner();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        border: Border.all(color: const Color(0xFFF59E0B)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: Color(0xFFB45309)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.t('lifestyleDisclaimerText'),
              style: const TextStyle(fontSize: 12, color: Color(0xFF7C2D12)),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandingFooter extends StatelessWidget {
  const _BrandingFooter();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Text(
        l10n.t('schedulingPoweredBy'),
        style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
      ),
    );
  }
}
