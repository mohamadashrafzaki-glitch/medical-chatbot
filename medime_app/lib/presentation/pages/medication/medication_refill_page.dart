import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/error_parser.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../widgets/widgets.dart';

class MedicationRefillPage extends StatefulWidget {
  final String medicationId;
  final String medicationName;
  final String dosage;
  final int daysRemaining;

  const MedicationRefillPage({
    super.key,
    required this.medicationId,
    required this.medicationName,
    required this.dosage,
    required this.daysRemaining,
  });

  @override
  State<MedicationRefillPage> createState() => _MedicationRefillPageState();
}

class _MedicationRefillPageState extends State<MedicationRefillPage> {
  final MedicationRepository _repo = GetIt.I<MedicationRepository>();
  final TextEditingController _notesController = TextEditingController();

  // Single-select: the backend order contract takes exactly one pharmacyId.
  String? _selectedPharmacyId;
  List<_PharmacyOption> _pharmacies = const [];
  bool _loadingPharmacies = true;
  String? _loadError;
  bool _submitting = false;

  // Patient-chosen amount to order. Min 1, defaults to 1.
  int _quantity = 1;

  @override
  void initState() {
    super.initState();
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
                unitPrice: _priceForMedication(p['inventory']),
              ))
          .where((p) => p.id.isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() {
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

  /// Pulls the unit price for this medication from a pharmacy's inventory
  /// array (directory shape: [{name, dosage, price, ...}]). Falls back to 0
  /// when the drug isn't found — the backend then records a 0 line price.
  double _priceForMedication(dynamic inventory) {
    if (inventory is! List) return 0;
    final target = widget.medicationName.trim().toLowerCase();
    for (final item in inventory) {
      if (item is! Map) continue;
      final name = (item['name'] ?? '').toString().trim().toLowerCase();
      if (name == target) {
        return (item['price'] as num?)?.toDouble() ?? 0;
      }
    }
    return 0;
  }

  void _changeQuantity(int delta) {
    setState(() => _quantity = (_quantity + delta).clamp(1, 999));
  }

  Future<void> _submit() async {
    final pharmacyId = _selectedPharmacyId;
    if (pharmacyId == null || _submitting) return;
    final selected = _pharmacies.firstWhere(
      (p) => p.id == pharmacyId,
      orElse: () => const _PharmacyOption(id: '', name: '', area: ''),
    );
    setState(() => _submitting = true);
    try {
      await _repo.orderRefill(
        pharmacyId: pharmacyId,
        medicationName: widget.medicationName,
        quantity: _quantity,
        dosage: widget.dosage,
        price: selected.unitPrice,
        notes: _notesController.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).t('orderSubmitted'))),
      );
      context.pop();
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
    final count = _selectedPharmacyId != null ? 1 : 0;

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

                // Medication info card (from constructor params)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.primary, width: 1.5),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))],
                  ),
                  child: Row(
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
                              widget.medicationName,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textLight1),
                            ),
                            const SizedBox(height: 2),
                            if (widget.dosage.isNotEmpty)
                              Text(
                                widget.dosage,
                                style: const TextStyle(fontSize: 13, color: AppColors.textLight3),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        '${widget.daysRemaining}d left',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: widget.daysRemaining <= 7 ? AppColors.danger : AppColors.textLight3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Quantity stepper
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderLight),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))],
                  ),
                  child: Row(
                    children: [
                      Text(
                        l10n.t('quantity').toUpperCase(),
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textLight3, letterSpacing: 0.8),
                      ),
                      const Spacer(),
                      _QtyButton(
                        icon: Icons.remove,
                        enabled: _quantity > 1,
                        onTap: () => _changeQuantity(-1),
                      ),
                      Container(
                        width: 48,
                        alignment: Alignment.center,
                        child: Text(
                          '$_quantity',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textLight1),
                        ),
                      ),
                      _QtyButton(
                        icon: Icons.add,
                        enabled: true,
                        onTap: () => _changeQuantity(1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Pharmacy selection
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

                // Notes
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
                          '$count pharmacy${count == 1 ? '' : ' locations'} selected · ~2–4 hours',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.blue),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                GradientButton(
                  label: _submitting ? '...' : l10n.t('submitRefillRequest'),
                  onTap: (count > 0 && !_submitting) ? _submit : null,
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

class _PharmacyOption {
  final String id;
  final String name;
  final String area;
  final double unitPrice;
  const _PharmacyOption({
    required this.id,
    required this.name,
    required this.area,
    this.unitPrice = 0,
  });
}
