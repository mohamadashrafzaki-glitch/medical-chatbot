import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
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
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: BlocBuilder<SummaryBloc, SummaryState>(
        builder: (context, state) {
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: GradientHeader(title: 'Health Summaries', bottomPadding: 20),
              ),
              if (state is SummaryLoading)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state is SummaryError)
                SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Failed to load summaries', style: TextStyle(color: AppColors.textLight3)),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () => context.read<SummaryBloc>().add(LoadSummaries()),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (state is SummaryLoaded && state.summaries.isEmpty)
                const SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('No summaries yet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textLight1)),
                        SizedBox(height: 6),
                        Text('Chat with DoctorBot to generate health summaries', style: TextStyle(fontSize: 13, color: AppColors.textLight3)),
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
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final ChatSummaryDto summary;
  const _SummaryCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            summary.title ?? 'Health Summary',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textLight1),
          ),
          if (summary.symptoms != null) ...[
            const SizedBox(height: 10),
            _SectionLabel(label: 'Symptoms'),
            const SizedBox(height: 4),
            Text(summary.symptoms!, style: const TextStyle(fontSize: 13, color: AppColors.textLight2, height: 1.5)),
          ],
          if (summary.recommendations != null) ...[
            const SizedBox(height: 10),
            _SectionLabel(label: 'Recommendations'),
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
