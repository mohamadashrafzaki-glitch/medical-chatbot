import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/report_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/reports/reports_bloc.dart';
import '../../widgets/widgets.dart';

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ReportsBloc(GetIt.I<ReportRepository>())..add(LoadReports()),
      child: const _ReportsView(),
    );
  }
}

class _ReportsView extends StatelessWidget {
  const _ReportsView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: BlocBuilder<ReportsBloc, ReportsState>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: () async {
              context.read<ReportsBloc>().add(LoadReports());
              await context.read<ReportsBloc>().stream
                  .firstWhere((s) => s is! ReportsLoading);
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: GradientHeader(title: l10n.t('myReportsTitle'), bottomPadding: 20),
                ),
              if (state is ReportsLoading)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state is ReportsError)
                SliverFillRemaining(
                  child: AppErrorView(
                    message: state.message,
                    onRetry: () => context.read<ReportsBloc>().add(LoadReports()),
                  ),
                )
              else if (state is ReportsLoaded && state.reports.isEmpty)
                SliverFillRemaining(
                  child: Center(
                    child: Text(l10n.t('noReportsYet'), style: const TextStyle(color: AppColors.textLight3)),
                  ),
                )
              else if (state is ReportsLoaded)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ReportCard(report: state.reports[i]),
                      ),
                      childCount: state.reports.length,
                    ),
                  ),
                ),
            ],
            ),
          );
        },
      ),
    );
  }
}

class ReportDetailPage extends StatelessWidget {
  final String reportId;
  const ReportDetailPage({super.key, required this.reportId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ReportsBloc(GetIt.I<ReportRepository>())..add(LoadReports()),
      child: _ReportDetailView(reportId: reportId),
    );
  }
}

class _ReportDetailView extends StatelessWidget {
  final String reportId;
  const _ReportDetailView({required this.reportId});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<ReportsBloc, ReportsState>(
      builder: (context, state) {
        ReportDto? report;
        if (state is ReportsLoaded) {
          try {
            report = state.reports.firstWhere((r) => r.id == reportId);
          } catch (_) {}
        }

        return Scaffold(
          backgroundColor: AppColors.bgLight,
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: GradientHeader(
                  title: report?.title ?? l10n.t('myReportsTitle'),
                  bottomPadding: 20,
                  leading: GestureDetector(
                    onTap: () => Navigator.of(context).maybePop(),
                    child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 24),
                  ),
                ),
              ),
              if (state is ReportsLoading)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (report == null)
                SliverFillRemaining(
                  child: Center(child: Text(l10n.t('reportNotFound'), style: const TextStyle(color: AppColors.textLight3))),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.all(20),
                  sliver: SliverToBoxAdapter(
                    child: AppCard(
                      margin: EdgeInsets.zero,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report.title ?? l10n.t('myReportsTitle'),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textLight1),
                          ),
                          const SizedBox(height: 8),
                          if (report.doctorName != null)
                            Text(report.doctorName!, style: const TextStyle(fontSize: 14, color: AppColors.textLight2)),
                          if (report.reportDate != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(report.reportDate!, style: const TextStyle(fontSize: 13, color: AppColors.textLight3)),
                            ),
                          if (report.diagnosis != null) ...[
                            const SizedBox(height: 16),
                            Text(l10n.t('diagnosisSection').toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textLight3, letterSpacing: 0.6)),
                            const SizedBox(height: 6),
                            Text(report.diagnosis!, style: const TextStyle(fontSize: 14, color: AppColors.textLight1, height: 1.6)),
                          ],
                          if (report.symptoms != null) ...[
                            const SizedBox(height: 12),
                            Text(l10n.t('symptomsSection').toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textLight3, letterSpacing: 0.6)),
                            const SizedBox(height: 6),
                            Text(report.symptoms!, style: const TextStyle(fontSize: 14, color: AppColors.textLight2, height: 1.6)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ReportCard extends StatelessWidget {
  final ReportDto report;
  const _ReportCard({required this.report});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(16),
      onTap: () => context.push('/report/${report.id}'),
      child: Row(
        children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Center(child: Text('📄', style: TextStyle(fontSize: 20))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  report.title ?? l10n.t('myReportsTitle'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textLight1),
                ),
                const SizedBox(height: 3),
                if (report.doctorName != null)
                  Text(report.doctorName!, style: const TextStyle(fontSize: 13, color: AppColors.textLight2)),
                if (report.reportDate != null)
                  Text(report.reportDate!, style: const TextStyle(fontSize: 12, color: AppColors.textLight3)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textLight3),
        ],
      ),
    );
  }
}
