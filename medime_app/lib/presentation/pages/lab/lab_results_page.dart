import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/report_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/lab_results/lab_results_bloc.dart';
import '../../widgets/widgets.dart';

class LabResultsPage extends StatelessWidget {
  const LabResultsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LabResultsBloc(GetIt.I<ReportRepository>())..add(LoadLabResults()),
      child: const _LabResultsView(),
    );
  }
}

class _LabResultsView extends StatelessWidget {
  const _LabResultsView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Column(
        children: [
          GradientHeader(title: l10n.t('labResults')),
          Expanded(
            child: BlocBuilder<LabResultsBloc, LabState>(
              builder: (context, state) {
                if (state is LabLoading || state is LabInitial) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (state is LabError) {
                  return AppErrorView(
                    message: state.message,
                    onRetry: () => context.read<LabResultsBloc>().add(LoadLabResults()),
                  );
                }
                if (state is LabLoaded) {
                  final results = state.results;
                  return RefreshIndicator(
                    onRefresh: () async {
                      context.read<LabResultsBloc>().add(LoadLabResults());
                      await context.read<LabResultsBloc>().stream
                          .firstWhere((s) => s is! LabLoading);
                    },
                    child: results.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.only(top: 16, bottom: 32),
                            children: [
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(32),
                                  child: Text(
                                    l10n.t('noLabResultsYet'),
                                    style: const TextStyle(fontSize: 15, color: AppColors.textLight2),
                                  ),
                                ),
                              ),
                              _DoctorBotHint(),
                            ],
                          )
                        : ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.only(top: 16, bottom: 32),
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                                child: Text(
                                  l10n.t('allResults'),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textLight1,
                                  ),
                                ),
                              ),
                              for (final result in results)
                                _LabResultCard(result: result),
                              _DoctorBotHint(),
                            ],
                          ),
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
}

class _DoctorBotHint extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCard(
      variant: AppCardVariant.success,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('🤖', style: TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.t('askDoctorBotExplain'),
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF065F46),
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LabResultCard extends StatelessWidget {
  final ReportDto result;
  const _LabResultCard({required this.result});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  result.title ?? l10n.t('labResult'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textLight1,
                  ),
                ),
              ),
            ],
          ),
          if (result.doctorName != null && result.doctorName!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              result.doctorName!,
              style: const TextStyle(fontSize: 13, color: AppColors.textLight3),
            ),
          ],
          if (result.reportDate != null && result.reportDate!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              result.reportDate!,
              style: const TextStyle(fontSize: 13, color: AppColors.textLight3),
            ),
          ],
          const SizedBox(height: 10),
          const Divider(color: AppColors.borderLight, height: 1),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () {
              if (result.id != null) context.push('/report/${result.id}');
            },
            child: Text(
              l10n.t('viewFullReport'),
              style: const TextStyle(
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
}
