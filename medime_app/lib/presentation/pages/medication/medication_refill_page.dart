import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/error_parser.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../widgets/widgets.dart';

/// One medication line in a (possibly multi-med) refill order.
class RefillMed {
  final String id;
  final String name;
  final String dosage;
  final int daysRemaining;
  final int dosesPerDay;
  const RefillMed({
    required this.id,
    required this.name,
    this.dosage = '',
    this.daysRemaining = 0,
    this.dosesPerDay = 1,
  });
}

class MedicationRefillPage extends StatefulWidget {
  /// The medications to refill together in ONE order (>= 1).
  final List<RefillMed> meds;

  const MedicationRefillPage({super.key, required this.meds});

  @override
  State<MedicationRefillPage> createState() => _MedicationRefillPageState();
}

class _MedicationRefillPageState extends State<MedicationRefillPage> {
  final MedicationRepository _repo = GetIt.I<MedicationRepository>();
  final TextEditingController _notesController = TextEditingController();

  // Single shared pharmacy for the whole order (backend takes one pharmacyId).
  String? _selectedPharmacyId;
  List<Map<String, dynamic>> _pharmacyRows = const [];
  List<_PharmacyOption> _pharmacies = const [];
  bool _loadingPharmacies = true;
  String? _loadError;
  bool _submitting = false;

  // Per-med ordered quantity, keyed by med id. Min 1, defaults to 1.
  final Map<String, int> _quantities = {};

  // Per-med applied duration in days (for the "N/day × D days" hint). Cleared
  // when the user manually overrides via the +/- stepper.
  final Map<String, int> _appliedDays = {};

  @override
  void initState() {
    super.initState();
    for (final m in widget.meds) {
      _quantities[m.id] = 1;
    }
    _loadPharmacies();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadPharmacies() async {
    setState(() {
      _loadingPharmacies = true;
      _loadError = null;
    });
    try {
      final rows = await _repo.getPharmacyDirectory();
      final options = rows
          .map((p) => _PharmacyOption(
                id: (p['id'] ?? '').toString(),
                name: (p['name'] ?? 'Pharmacy').toString(),
                area: (p['city'] ?? p['address'] ?? '').toString(),
              ))
          .where((p) => p.id.isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() {
        _pharmacyRows = rows;
        _pharmacies = options;
        _selectedPharmacyId = options.isNotEmpty ? options.first.id : null;
        _loadingPharmacies = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = parseApiError(e);
        _loadingPharmacies = false;
      });
    }
  }

  void _selectPharmacy(String id) {
    setState(() => _selectedPharmacyId = id);
  }

  /// Per-med unit price resolved from the selected pharmacy's inventory
  /// (directory shape: [{name, dosage, price, ...}]). Falls back to 0 when
  /// the drug isn't found — the backend then records a 0 line price.
  double _priceFor(String medicationName) {
    final pharmacyId = _selectedPharmacyId;
    if (pharmacyId == null) return 0;
    final row = _pharmacyRows.firstWhere(
      (p) => (p['id'] ?? '').toString() == pharmacyId,
      orElse: () => const {},
    );
    final inventory = row['inventory'];
    if (inventory is! List) return 0;
    final target = medicationName.trim().toLowerCase();
    for (final item in inventory) {
      if (item is! Map) continue;
      final name = (item['name'] ?? '').toString().trim().toLowerCase();
      if (name == target) {
        // Postgres NUMERIC arrives as a String — never `as num`.
        return num.tryParse('${item['price'] ?? ''}')?.toDouble() ?? 0;
      }
    }
    return 0;
  }

  void _changeQuantity(String medId, int delta) {
    setState(() {
      final current = _quantities[medId] ?? 1;
      _quantities[medId] = (current + delta).clamp(1, 999);
      _appliedDays.remove(medId); // manual override clears the duration hint
    });
  }

  void _applyDuration(RefillMed med, int days) {
    setState(() {
      final dpd = med.dosesPerDay < 1 ? 1 : med.dosesPerDay;
      _quantities[med.id] = (dpd * days).clamp(1, 999);
      _appliedDays[med.id] = days;
    });
  }

  Future<void> _submit() async {
    final pharmacyId = _selectedPharmacyId;
    if (pharmacyId == null || _submitting) return;
    setState(() => _submitting = true);
    try {
      final items = widget.meds
          .map((m) => {
                'name': m.name,
                'dosage': m.dosage,
                'quantity': _quantities[m.id] ?? 1,
                'price': _priceFor(m.name),
              })
          .toList();
      final result = await _repo.orderRefillBatch(
        pharmacyId: pharmacyId,
        items: items,
        notes: _notesController.text.trim(),
      );
      if (!mounted) return;
      final pharmacyName = _pharmacies
          .firstWhere(
            (p) => p.id == pharmacyId,
            orElse: () => const _PharmacyOption(id: '', name: '', area: ''),
          )
          .name;
      // Postgres NUMERIC may arrive as a String — never `as num`.
      final total = num.tryParse('${result['total'] ?? ''}')?.toDouble() ?? 0;
      context.go('/order-confirmation', extra: {
        'orderNumber': (result['orderNumber'] ?? '').toString(),
        'pharmacyName': pharmacyName,
        'total': total,
        'items': items,
        'orderId': result['orderId']?.toString(),
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(parseApiError(e))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canSubmit = _selectedPharmacyId != null && !_submitting;

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: GradientHeader(
              title: l10n.t('requestRefill'),
              leading: GestureDetector(
                onTap: () => context.pop(),
                child: Row(children: [
                  const Icon(Icons.arrow_back_ios, color: Colors.white, size: 18),
                  const SizedBox(width: 4),
                  Text(l10n.t('back'), style: const TextStyle(color: Colors.white, fontSize: 14)),
                ]),
              ),
              bottomPadding: 20,
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate([

                // Section label
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    l10n.t('medications').toUpperCase(),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textLight3, letterSpacing: 0.8),
                  ),
                ),

                // One row per medication: info + its own quantity stepper.
                for (final med in widget.meds) ...[
                  _MedRow(
                    med: med,
                    quantity: _quantities[med.id] ?? 1,
                    appliedDays: _appliedDays[med.id],
                    onDecrease: () => _changeQuantity(med.id, -1),
                    onIncrease: () => _changeQuantity(med.id, 1),
                    onApplyDuration: (days) => _applyDuration(med, days),
                    quantityLabel: l10n.t('quantity'),
                    durationLabel: l10n.t('duration'),
                    daysLabel: l10n.t('days'),
                    perDayLabel: l10n.t('perDay'),
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 4),

                // Shared pharmacy selection
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderLight),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
                        child: Text(
                          'SELECT PHARMACY',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textLight3, letterSpacing: 0.8),
                        ),
                      ),
                      if (_loadingPharmacies)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (_loadError != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                          child: AppErrorView(
                            message: _loadError!,
                            onRetry: _loadPharmacies,
                          ),
                        )
                      else if (_pharmacies.isEmpty)
                        const Padding(
                          padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
                          child: Text(
                            'No pharmacies available right now.',
                            style: TextStyle(fontSize: 13, color: AppColors.textLight3),
                          ),
                        )
                      else
                      ..._pharmacies.asMap().entries.map((entry) {
                        final i = entry.key;
                        final pharmacy = entry.value;
                        final selected = _selectedPharmacyId == pharmacy.id;
                        return Column(
                          children: [
                            GestureDetector(
                              onTap: () => _selectPharmacy(pharmacy.id),
                              child: Container(
                                color: Colors.transparent,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 24, height: 24,
                                      decoration: BoxDecoration(
                                        color: selected ? AppColors.success.withOpacity(0.12) : Colors.transparent,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: selected ? AppColors.success : AppColors.borderLight,
                                          width: 2,
                                        ),
                                      ),
                                      child: selected
                                          ? const Icon(Icons.check, color: AppColors.success, size: 16)
                                          : null,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            pharmacy.name,
                                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight1),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            pharmacy.area,
                                            style: const TextStyle(fontSize: 12, color: AppColors.textLight3),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (selected)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppColors.success.withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: const Text('Selected', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.success)),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            if (i < _pharmacies.length - 1)
                              const Divider(height: 1, color: AppColors.borderLight),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Shared notes
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: TextField(
                    controller: _notesController,
                    maxLines: 4,
                    style: const TextStyle(fontSize: 14, color: AppColors.textLight1),
                    decoration: const InputDecoration(
                      hintText: 'Add notes for the pharmacist (optional)...',
                      hintStyle: TextStyle(color: AppColors.textLight3, fontSize: 14),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.all(16),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Summary banner
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.blue.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.blue.withOpacity(0.25)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: AppColors.blue, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${widget.meds.length} ${widget.meds.length == 1 ? 'medication' : 'medications'} · ~2–4 hours',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.blue),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                GradientButton(
                  label: _submitting ? '...' : l10n.t('submitRefillRequest'),
                  onTap: canSubmit ? _submit : null,
                  margin: EdgeInsets.zero,
                  height: 56,
                  fontSize: 16,
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

/// A single medication row with its own quantity stepper.
class _MedRow extends StatelessWidget {
  final RefillMed med;
  final int quantity;
  final int? appliedDays;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final ValueChanged<int> onApplyDuration;
  final String quantityLabel;
  final String durationLabel;
  final String daysLabel;
  final String perDayLabel;
  const _MedRow({
    required this.med,
    required this.quantity,
    required this.appliedDays,
    required this.onDecrease,
    required this.onIncrease,
    required this.onApplyDuration,
    required this.quantityLabel,
    required this.durationLabel,
    required this.daysLabel,
    required this.perDayLabel,
  });

  static const List<int> _presets = [7, 14, 30, 90];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40, height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.medication, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      med.name,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textLight1),
                    ),
                    if (med.dosage.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        med.dosage,
                        style: const TextStyle(fontSize: 13, color: AppColors.textLight3),
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                '${med.daysRemaining}d left',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: med.daysRemaining <= 7 ? AppColors.danger : AppColors.textLight3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.borderLight),
          const SizedBox(height: 10),
          // Duration presets — tapping sets quantity = dosesPerDay × days.
          Text(
            durationLabel.toUpperCase(),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textLight3, letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final days in _presets)
                _DurationChip(
                  label: '$days $daysLabel',
                  selected: appliedDays == days,
                  onTap: () => onApplyDuration(days),
                ),
            ],
          ),
          if (appliedDays != null) ...[
            const SizedBox(height: 6),
            Text(
              '${med.dosesPerDay < 1 ? 1 : med.dosesPerDay}$perDayLabel × $appliedDays $daysLabel',
              style: const TextStyle(fontSize: 12, color: AppColors.textLight3, fontWeight: FontWeight.w500),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                quantityLabel.toUpperCase(),
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textLight3, letterSpacing: 0.8),
              ),
              const Spacer(),
              _QtyButton(
                icon: Icons.remove,
                enabled: quantity > 1,
                onTap: onDecrease,
              ),
              Container(
                width: 48,
                alignment: Alignment.center,
                child: Text(
                  '$quantity',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textLight1),
                ),
              ),
              _QtyButton(
                icon: Icons.add,
                enabled: true,
                onTap: onIncrease,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  const _QtyButton({required this.icon, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: enabled ? AppColors.primary.withOpacity(0.1) : AppColors.borderLight.withOpacity(0.4),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: enabled ? AppColors.primary : AppColors.borderLight),
        ),
        child: Icon(icon, size: 18, color: enabled ? AppColors.primary : AppColors.textLight3),
      ),
    );
  }
}

class _DurationChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _DurationChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.borderLight,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.primary : AppColors.textLight2,
          ),
        ),
      ),
    );
  }
}

class _PharmacyOption {
  final String id;
  final String name;
  final String area;
  const _PharmacyOption({
    required this.id,
    required this.name,
    required this.area,
  });
}
