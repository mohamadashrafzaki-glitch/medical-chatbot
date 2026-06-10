import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/medical_history/medical_history_bloc.dart';
import '../../widgets/widgets.dart';
import 'medical_history_detail_sheets.dart';

enum MedHistoryCategory { prescriptions, labResults, pendingReferrals }

extension on MedHistoryCategory {
  String get label => switch (this) {
        MedHistoryCategory.prescriptions => 'Prescriptions',
        MedHistoryCategory.labResults => 'Lab Results',
        MedHistoryCategory.pendingReferrals => 'Pending Referrals',
      };

  IconData get icon => switch (this) {
        MedHistoryCategory.prescriptions => Icons.medication_outlined,
        MedHistoryCategory.labResults => Icons.science_outlined,
        MedHistoryCategory.pendingReferrals => Icons.pending_actions_outlined,
      };

  Color get color => switch (this) {
        MedHistoryCategory.prescriptions => AppColors.success,
        MedHistoryCategory.labResults => AppColors.blue,
        MedHistoryCategory.pendingReferrals => AppColors.warn,
      };
}

class MedicalHistoryPage extends StatelessWidget {
  const MedicalHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MedHistoryBloc(GetIt.I<UserRepository>())..add(LoadMedicalHistory()),
      child: const _MedicalHistoryView(),
    );
  }
}

class _MedicalHistoryView extends StatefulWidget {
  const _MedicalHistoryView();

  @override
  State<_MedicalHistoryView> createState() => _MedicalHistoryViewState();
}

class _MedicalHistoryViewState extends State<_MedicalHistoryView> {
  MedHistoryCategory _selected = MedHistoryCategory.prescriptions;

  String _str(Map<String, dynamic> e, List<String> keys, {String fallback = ''}) {
    for (final k in keys) {
      final v = e[k];
      if (v != null && v.toString().trim().isNotEmpty) return v.toString();
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Column(
        children: [
          const GradientHeader(
            title: 'Medical History',
            subtitle: 'Your complete health timeline',
          ),
          Expanded(
            child: BlocBuilder<MedHistoryBloc, MedHistoryState>(
              builder: (context, state) {
                if (state is MedHistoryLoading || state is MedHistoryInitial) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (state is MedHistoryError) {
                  return AppErrorView(
                    message: state.message,
                    onRetry: () => context.read<MedHistoryBloc>().add(LoadMedicalHistory()),
                  );
                }

                if (state is MedHistoryLoaded) {
                  return Column(
                    children: [
                      _categoryMenu(),
                      Expanded(child: _categoryList(state.bundle)),
                    ],
                  );
                }

                return const SizedBox.shrink();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryMenu() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: MedHistoryCategory.values.map((c) {
          final active = c == _selected;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => setState(() => _selected = c),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: active ? c.color : AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: active ? c.color : AppColors.borderLight,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(c.icon, size: 18, color: active ? Colors.white : c.color),
                    const SizedBox(width: 6),
                    Text(
                      c.label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: active ? Colors.white : AppColors.textLight1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _categoryList(MedicalHistoryBundle bundle) {
    final (items, empty) = switch (_selected) {
      MedHistoryCategory.prescriptions => (bundle.prescriptions, 'No prescriptions yet'),
      MedHistoryCategory.labResults => (bundle.labResults, 'No lab results yet'),
      MedHistoryCategory.pendingReferrals => (bundle.pendingReferrals, 'No pending referrals'),
    };

    if (items.isEmpty) return _emptyState(empty);

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) => _card(items[i]),
    );
  }

  Widget _card(Map<String, dynamic> e) {
    final (title, subtitle, meta) = switch (_selected) {
      MedHistoryCategory.prescriptions => (
          _str(e, ['diagnosis'], fallback: 'Prescription'),
          _str(e, ['symptoms', 'notes']),
          _str(e, ['doctor_name']),
        ),
      MedHistoryCategory.labResults => (
          _str(e, ['title'], fallback: 'Lab Result'),
          _str(e, ['notes']),
          _str(e, ['doctor_name']),
        ),
      MedHistoryCategory.pendingReferrals => (
          _str(e, ['reason'], fallback: 'Lab Referral'),
          _str(e, ['lab_name'], fallback: 'Awaiting results'),
          _str(e, ['doctor_name']),
        ),
    };
    final date = _str(e, ['date', 'created_at']);
    final color = _selected.color;

    return GestureDetector(
      onTap: () => _openDetailSheet(e),
      child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(_selected.icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textLight1,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 13, color: AppColors.textLight2),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (meta.isNotEmpty) ...[
                      Icon(Icons.person_outline, size: 13, color: AppColors.textLight3),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          meta,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: AppColors.textLight3),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    if (date.isNotEmpty) ...[
                      Icon(Icons.calendar_today_outlined, size: 12, color: AppColors.textLight3),
                      const SizedBox(width: 3),
                      Text(
                        date,
                        style: const TextStyle(fontSize: 12, color: AppColors.textLight3),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  void _openDetailSheet(Map<String, dynamic> e) {
    switch (_selected) {
      case MedHistoryCategory.prescriptions:
        showPrescriptionDetailSheet(context, e);
      case MedHistoryCategory.labResults:
        showLabResultDetailSheet(context, e);
      case MedHistoryCategory.pendingReferrals:
        showReferralDetailSheet(context, e);
    }
  }

  Widget _emptyState(String message) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🏥', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 16),
          Text(
            message,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textLight1,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Records will appear here',
            style: TextStyle(fontSize: 14, color: AppColors.textLight3),
          ),
        ],
      ),
    );
  }
}
