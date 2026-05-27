import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/medical_history/medical_history_bloc.dart';
import '../../widgets/widgets.dart';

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

class _MedicalHistoryView extends StatelessWidget {
  const _MedicalHistoryView();

  Color _colorForType(String? type) => switch (type) {
    'appointment' => AppColors.primary,
    'lab_result'  => AppColors.blue,
    'prescription' => AppColors.success,
    'referral'    => AppColors.warn,
    _             => AppColors.textLight3,
  };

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
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          state.message,
                          style: const TextStyle(fontSize: 14, color: AppColors.textLight2),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () => context.read<MedHistoryBloc>().add(LoadMedicalHistory()),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  );
                }

                if (state is MedHistoryLoaded) {
                  if (state.events.isEmpty) {
                    return const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('🏥', style: TextStyle(fontSize: 48)),
                          SizedBox(height: 16),
                          Text(
                            'No medical history yet',
                            style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700,
                              color: AppColors.textLight1,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Your health timeline will appear here',
                            style: TextStyle(fontSize: 14, color: AppColors.textLight3),
                          ),
                        ],
                      ),
                    );
                  }

                  final events = state.events;
                  final last = events.length - 1;
                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: events.length,
                    itemBuilder: (_, i) {
                      final e = events[i];
                      final type = e['type'] as String?;
                      final title = (e['title'] ?? e['event_type'] ?? 'Event') as String;
                      final subtitle = (e['description'] ?? e['notes'] ?? '') as String;
                      final date = (e['created_at'] ?? e['date'] ?? '') as String;

                      return TimelineItem(
                        date: date,
                        title: title,
                        subtitle: subtitle,
                        dotColor: _colorForType(type),
                        isLast: i == last,
                      );
                    },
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
