import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/medication_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/medications/medications_bloc.dart';
import '../../widgets/widgets.dart';

class MedicationsPage extends StatelessWidget {
  const MedicationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MedicationsBloc(GetIt.I<MedicationRepository>())..add(LoadMedications()),
      child: const _MedicationsView(),
    );
  }
}

class _MedicationsView extends StatelessWidget {
  const _MedicationsView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/add-medication'),
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: Column(
        children: [
          GradientHeader(
            title: l10n.t('myMedications'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () => context.push('/my-orders'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.receipt_long, size: 14, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(l10n.t('myOrders'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => context.push('/pharmacy-order'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('💊', style: TextStyle(fontSize: 14)),
                        const SizedBox(width: 4),
                        Text(l10n.t('order'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: BlocBuilder<MedicationsBloc, MedsState>(
              builder: (context, state) {
                if (state is MedsLoading || state is MedsInitial) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (state is MedsError) {
                  return AppErrorView(
                    message: state.message,
                    onRetry: () => context.read<MedicationsBloc>().add(LoadMedications()),
                  );
                }
                if (state is MedsLoaded) {
                  final meds = state.meds;
                  final lowStockMeds = meds
                      .where((m) => m.stockDoses != null && m.stockDoses! < 5)
                      .toList();
                  return RefreshIndicator(
                    onRefresh: () async {
                      context.read<MedicationsBloc>().add(LoadMedications());
                      await context.read<MedicationsBloc>().stream
                          .firstWhere((s) => s is! MedsLoading);
                    },
                    child: meds.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(
                                height: 400,
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(32),
                                    child: Text(
                                      l10n.t('noMedications'),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 15, color: AppColors.textLight2),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.only(top: 16, bottom: 32),
                            children: [
                              if (lowStockMeds.isNotEmpty)
                                AppCard(
                                  variant: AppCardVariant.warn,
                                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      const Text('⚠️', style: TextStyle(fontSize: 20)),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              l10n.t('refillNeededSoon'),
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF78350F),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${lowStockMeds.first.name ?? 'Medication'} — ${lowStockMeds.first.stockDoses ?? 0} ${l10n.t('dosesRemaining')}',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: Color(0xFF92400E),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      GestureDetector(
                                        onTap: () => context.go(
                                          '/medication-refill/${lowStockMeds.first.id ?? ''}',
                                          extra: {
                                            'medicationName': lowStockMeds.first.name ?? 'Medication',
                                            'dosage': lowStockMeds.first.dosage ?? '',
                                            'daysRemaining': lowStockMeds.first.stockDoses ?? 0,
                                          },
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF59E0B),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            l10n.t('refill'),
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                                child: Text(
                                  l10n.t('activePrescriptions'),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textLight1,
                                  ),
                                ),
                              ),
                              for (final med in meds)
                                _MedicationCard(med: med),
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

class _MedicationCard extends StatelessWidget {
  final MedicationDto med;
  const _MedicationCard({required this.med});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final stock = med.stockDoses ?? 0;
    final daysColor = stock <= 7 ? AppColors.danger : AppColors.textLight2;
    final isTaken = med.isTaken ?? false;

    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(16),
      child: Opacity(
        opacity: isTaken ? 0.6 : 1.0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text('💊', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    med.name ?? 'Medication',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textLight1,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => context.read<MedicationsBloc>().add(
                        ToggleMedicationTaken(med.id!),
                      ),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: isTaken
                          ? AppColors.success.withOpacity(0.12)
                          : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isTaken ? AppColors.success : AppColors.borderLight,
                        width: 2,
                      ),
                    ),
                    child: isTaken
                        ? const Icon(Icons.check, color: AppColors.success, size: 16)
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (med.dosage != null && med.dosage!.isNotEmpty)
              Text(
                med.dosage!,
                style: const TextStyle(fontSize: 14, color: AppColors.textLight2),
              ),
            if (med.frequency != null && med.frequency!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                med.frequency!,
                style: const TextStyle(fontSize: 13, color: AppColors.textLight3),
              ),
            ],
            const SizedBox(height: 10),
            const Divider(color: AppColors.borderLight, height: 1),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  '${l10n.t('dosesRemaining')}: $stock',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: daysColor,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => context.read<MedicationsBloc>().add(
                        DeleteMedication(med.id!),
                      ),
                  child: const Icon(Icons.delete_outline, size: 18, color: AppColors.textLight3),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
