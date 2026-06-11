import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/intl.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/chat_summary_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/summary/summary_bloc.dart';
import '../../widgets/widgets.dart';

class SummaryPage extends StatelessWidget {
  const SummaryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SummaryBloc(GetIt.I<ChatRepository>())..add(LoadSummaries()),
      child: const _SummaryView(),
    );
  }
}

class _SummaryView extends StatelessWidget {
  const _SummaryView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: BlocBuilder<SummaryBloc, SummaryState>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: () async {
              context.read<SummaryBloc>().add(LoadSummaries());
              await context.read<SummaryBloc>().stream
                  .firstWhere((s) => s is! SummaryLoading);
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
              SliverToBoxAdapter(
                child: GradientHeader(title: l10n.t('healthSummaries'), bottomPadding: 20),
              ),
              if (state is SummaryLoading)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state is SummaryError)
                SliverFillRemaining(
                  child: AppErrorView(
                    message: state.message,
                    onRetry: () => context.read<SummaryBloc>().add(LoadSummaries()),
                  ),
                )
              else if (state is SummaryLoaded && state.summaries.isEmpty)
                SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(l10n.t('noSummariesYet'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textLight1)),
                        const SizedBox(height: 6),
                        Text(l10n.t('chatToDoctorBotForSummaries'), style: const TextStyle(fontSize: 13, color: AppColors.textLight3)),
                      ],
                    ),
                  ),
                )
              else if (state is SummaryLoaded)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _SummaryCard(summary: state.summaries[i]),
                      ),
                      childCount: state.summaries.length,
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

class _SummaryCard extends StatelessWidget {
  final ChatSummaryDto summary;
  const _SummaryCard({required this.summary});

  String? _formattedDate(String? raw) {
    if (raw == null) return null;
    final dt = DateTime.tryParse(raw);
    if (dt == null) return null;
    return DateFormat('MMM d, yyyy · h:mm a').format(dt.toLocal());
  }

  Future<void> _confirmDelete(BuildContext context, String id) async {
    final l10n = AppLocalizations.of(context);
    final bloc = context.read<SummaryBloc>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.t('deleteSummaryTitle')),
        content: Text(l10n.t('deleteSummaryContent')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.t('cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.t('delete'), style: const TextStyle(color: Color(0xFFDC2626))),
          ),
        ],
      ),
    );
    if (ok == true) bloc.add(DeleteSummary(id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  summary.title ?? l10n.t('healthSummaries'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textLight1),
                ),
              ),
              if (summary.id != null)
                InkWell(
                  onTap: () => _confirmDelete(context, summary.id!),
                  borderRadius: BorderRadius.circular(20),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.delete_outline, size: 20, color: AppColors.textLight3),
                  ),
                ),
            ],
          ),
          if (_formattedDate(summary.generatedAt) != null) ...[
            const SizedBox(height: 4),
            Text(
              _formattedDate(summary.generatedAt)!,
              style: const TextStyle(fontSize: 12, color: AppColors.textLight3),
            ),
          ],
          if (summary.symptoms != null) ...[
            const SizedBox(height: 10),
            _SectionLabel(label: l10n.t('summarySymptoms')),
            const SizedBox(height: 4),
            Text(summary.symptoms!, style: const TextStyle(fontSize: 13, color: AppColors.textLight2, height: 1.5)),
          ],
          if (summary.recommendations != null) ...[
            const SizedBox(height: 10),
            _SectionLabel(label: l10n.t('summaryRecommendations')),
            const SizedBox(height: 4),
            Text(summary.recommendations!, style: const TextStyle(fontSize: 13, color: AppColors.textLight2, height: 1.5)),
          ],
          if (summary.alertMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('⚠️', style: TextStyle(fontSize: 14)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      summary.alertMessage!,
                      style: const TextStyle(fontSize: 13, color: Color(0xFF92400E), height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label.toUpperCase(),
      style: const TextStyle(
        fontSize: 11, fontWeight: FontWeight.w700,
        color: AppColors.textLight3, letterSpacing: 0.6,
      ),
    );
  }
}
