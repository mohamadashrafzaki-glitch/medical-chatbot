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
import 'medication_refill_page.dart';

/// Derive doses-per-day for refill duration math:
/// 1) number of scheduled times if any; else
/// 2) a leading integer parsed from the frequency string; else
/// 3) default of 1.
int _dosesPerDay(MedicationDto m) {
  final times = m.scheduleTimes;
  if (times != null && times.isNotEmpty) return times.length;
  final freq = m.frequency;
  if (freq != null) {
    final match = RegExp(r'\d+').firstMatch(freq);
    if (match != null) {
      final n = int.tryParse(match.group(0)!);
      if (n != null && n > 0) return n;
    }
  }
  return 1;
}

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

class _MedicationsView extends StatefulWidget {
  const _MedicationsView();

  @override
  State<_MedicationsView> createState() => _MedicationsViewState();
}

class _MedicationsViewState extends State<_MedicationsView> {
  // Ids of medications the patient ticked for a combined refill order.
  final Set<String> _selectedIds = {};

  void _toggleSelected(String id) {
    setState(() {
      if (!_selectedIds.remove(id)) _selectedIds.add(id);
    });
  }

  void _refillSelected(List<MedicationDto> meds) {
    final chosen = meds
        .where((m) => m.id != null && _selectedIds.contains(m.id))
        .map((m) => RefillMed(
              id: m.id!,
              name: m.name ?? 'Medication',
              dosage: m.dosage ?? '',
              daysRemaining: m.stockDoses ?? 0,
              dosesPerDay: _dosesPerDay(m),
            ))
        .toList();
    if (chosen.isEmpty) return;
    // Reuse the existing route; multi-med list rides in extra['meds'].
    context.go('/medication-refill/${chosen.first.id}', extra: {'meds': chosen});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      floatingActionButton: _selectedIds.isEmpty
          ? FloatingActionButton(
              onPressed: () => context.push('/add-medication'),
              backgroundColor: AppColors.primary,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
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
                  // Drop selections for meds that no longer exist.
                  _selectedIds.removeWhere(
                    (id) => !meds.any((m) => m.id == id),
                  );
                  return Column(
                    children: [
                      Expanded(
                        child: RefreshIndicator(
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
                                                  'meds': [
                                                    RefillMed(
                                                      id: lowStockMeds.first.id ?? '',
                                                      name: lowStockMeds.first.name ?? 'Medication',
                                                      dosage: lowStockMeds.first.dosage ?? '',
                                                      daysRemaining: lowStockMeds.first.stockDoses ?? 0,
                                                      dosesPerDay: _dosesPerDay(lowStockMeds.first),
                                                    ),
                                                  ],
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
                                      _MedicationCard(
                                        med: med,
                                        selected: med.id != null && _selectedIds.contains(med.id),
                                        onToggleSelect: med.id != null
                                            ? () => _toggleSelected(med.id!)
                                            : null,
                                      ),
                                  ],
                                ),
                        ),
                      ),
                      if (_selectedIds.isNotEmpty)
                        _RefillSelectedBar(
                          count: _selectedIds.length,
                          onTap: () => _refillSelected(meds),
                        ),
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
}

/// Sticky bottom action bar shown when >= 1 medication is selected.
class _RefillSelectedBar extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  const _RefillSelectedBar({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          border: const Border(top: BorderSide(color: AppColors.borderLight)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, -2))],
        ),
        child: GradientButton(
          label: '${l10n.t('refillSelected')} ($count)',
          onTap: onTap,
          margin: EdgeInsets.zero,
          height: 52,
          fontSize: 16,
        ),
      ),
    );
  }
}

class _MedicationCard extends StatelessWidget {
  final MedicationDto med;
  final bool selected;
  final VoidCallback? onToggleSelect;
  const _MedicationCard({
    required this.med,
    this.selected = false,
    this.onToggleSelect,
  });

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
                // Multi-select checkbox for combined refill.
                GestureDetector(
                  onTap: onToggleSelect,
                  child: Container(
                    width: 24,
                    height: 24,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.primary.withOpacity(0.12) : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: selected ? AppColors.primary : AppColors.borderLight,
                        width: 2,
                      ),
                    ),
                    child: selected
                        ? const Icon(Icons.check, color: AppColors.primary, size: 16)
                        : null,
                  ),
                ),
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
                  onTap: () => _confirmDelete(context, l10n),
                  child: const Icon(Icons.delete_outline, size: 18, color: AppColors.textLight3),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, AppLocalizations l10n) async {
    final bloc = context.read<MedicationsBloc>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceLight,
        title: Text(l10n.t('deleteMedicationTitle')),
        content: Text(
          l10n.t('deleteMedicationConfirm').replaceFirst('{name}', med.name ?? ''),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(l10n.t('deleteBtn')),
          ),
        ],
      ),
    );
    if (confirmed == true && med.id != null) {
      bloc.add(DeleteMedication(med.id!));
    }
  }
}
