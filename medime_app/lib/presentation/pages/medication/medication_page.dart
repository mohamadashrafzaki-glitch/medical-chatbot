import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/utils/error_handler.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/models/medication_dto.dart';

class MedicationPage extends StatefulWidget {
  const MedicationPage({super.key});
  @override State<MedicationPage> createState() => _MedicationPageState();
}

class _MedicationPageState extends State<MedicationPage> {
  final _medRepo = getIt<MedicationRepository>();
  List<MedicationDto> _meds = [];
  final Set<String> _cart = {};
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try { _meds = await _medRepo.getMedications(); } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.t('medicationManager')), actions: [
        if (_cart.isNotEmpty) Badge(label: Text('${_cart.length}'), child:
          IconButton(icon: const Icon(Icons.shopping_cart), onPressed: _showCart)),
        IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: _showAddMedDialog),
      ]),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : ListView.builder(padding: const EdgeInsets.all(16), itemCount: _meds.length,
          itemBuilder: (_, i) {
            final med = _meds[i];
            final medName = med.name ?? '';
            return _MedCard(
              med: med,
              inCart: _cart.contains(medName),
              onToggleTaken: () async { await _medRepo.toggleTaken(med.id ?? ''); _load(); },
              onToggleCart: () => setState(() {
                _cart.contains(medName) ? _cart.remove(medName) : _cart.add(medName);
              }),
              onUpdateDoses: () => _showUpdateDosesDialog(med),
            );
          }),
    );
  }

  Future<void> _showAddMedDialog() async {
    final nameC = TextEditingController();
    final customDosageC = TextEditingController();
    final totalC = TextEditingController(text: '30');

    const dosageOptions = ['5mg', '10mg', '25mg', '50mg', '100mg', '200mg', '250mg', '500mg', '1000mg', 'Other'];
    const frequencyOptions = ['Once daily', 'Twice daily', 'Three times daily', 'Four times daily',
        'Every 6 hours', 'Every 8 hours', 'Every 12 hours', 'Weekly', 'As needed'];
    final freqTimeCount = <String, int>{
      'Once daily': 1, 'Twice daily': 2, 'Three times daily': 3, 'Four times daily': 4,
      'Every 6 hours': 4, 'Every 8 hours': 3, 'Every 12 hours': 2, 'Weekly': 1, 'As needed': 0,
    };

    String? selectedDosage;
    String? selectedFrequency;
    List<TimeOfDay?> times = [];

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Medication'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Medication Name')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: selectedDosage,
              decoration: const InputDecoration(labelText: 'Dosage'),
              items: dosageOptions.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
              onChanged: (v) => setDialogState(() => selectedDosage = v),
            ),
            if (selectedDosage == 'Other') ...[
              const SizedBox(height: 8),
              TextField(controller: customDosageC,
                decoration: const InputDecoration(labelText: 'Enter dosage (e.g. 750mg)')),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: selectedFrequency,
              decoration: const InputDecoration(labelText: 'Frequency'),
              items: frequencyOptions.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
              onChanged: (v) => setDialogState(() {
                selectedFrequency = v;
                times = List.filled(freqTimeCount[v] ?? 0, null);
              }),
            ),
            if (times.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...List.generate(times.length, (i) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: () async {
                    final t = await showTimePicker(
                        context: ctx, initialTime: times[i] ?? TimeOfDay.now());
                    if (t != null) setDialogState(() => times[i] = t);
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Dose ${i + 1} time',
                      suffixIcon: const Icon(Icons.access_time, size: 20),
                    ),
                    child: Text(
                      times[i] != null ? times[i]!.format(ctx) : 'Tap to set time',
                      style: TextStyle(
                        fontSize: 14,
                        color: times[i] != null ? null : AppColors.textSecondary),
                    ),
                  ),
                ),
              )),
            ],
            const SizedBox(height: 12),
            TextField(controller: totalC, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Total doses')),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameC.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                try {
                  final total = int.tryParse(totalC.text) ?? 30;
                  final dosageValue = selectedDosage == 'Other'
                      ? customDosageC.text.trim()
                      : (selectedDosage ?? '');
                  final scheduleTimes = times
                      .where((t) => t != null)
                      .map((t) =>
                          '${t!.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}')
                      .toList();
                  await _medRepo.addMedication({
                    'name': nameC.text.trim(),
                    'dosage': dosageValue,
                    'frequency': selectedFrequency ?? '',
                    'totalDoses': total,
                    'stockDoses': total,
                    if (scheduleTimes.isNotEmpty) 'scheduleTimes': scheduleTimes,
                  });
                  _load();
                } catch (e) {
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(friendlyError(e, fallback: 'Failed to add medication. Please try again.')),
                      backgroundColor: Colors.red));
                }
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    nameC.dispose();
    customDosageC.dispose();
    totalC.dispose();
  }

  Future<void> _showUpdateDosesDialog(MedicationDto med) async {
    final dosesC = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Doses received — ${med.name ?? 'medication'}'),
        content: TextField(
          controller: dosesC,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Number of doses received'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final doses = int.tryParse(dosesC.text);
              if (doses == null || doses <= 0) return;
              Navigator.pop(ctx);
              try {
                await _medRepo.updateMedicationDoses(med.id ?? '', doses, doses);
                _load();
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(friendlyError(e, fallback: 'Failed to update doses.')),
                    backgroundColor: Colors.red));
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    dosesC.dispose();
  }

  void _showCart() {
    showModalBottomSheet(context: context, isScrollControlled: true, shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Refill Cart (${_cart.length})', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        ..._cart.map((name) => ListTile(title: Text(name), trailing: IconButton(icon: const Icon(Icons.remove_circle_outline, color: AppColors.error),
          onPressed: () { setState(() => _cart.remove(name)); Navigator.pop(context); }))),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () { Navigator.pop(context); },
          child: const Text('Proceed to Checkout'))),
      ])),
    );
  }
}

class _MedCard extends StatelessWidget {
  final MedicationDto med;
  final bool inCart;
  final VoidCallback onToggleTaken, onToggleCart;
  final VoidCallback? onUpdateDoses;
  const _MedCard({required this.med, required this.inCart, required this.onToggleTaken, required this.onToggleCart, this.onUpdateDoses});

  @override
  Widget build(BuildContext context) {
    final stock = med.stockDoses ?? 0;
    final total = med.totalDoses ?? 1;
    final isLow = stock < (total * 0.2);
    final isTaken = med.isTaken == true;

    final lastTakenStr = med.lastTakenAt;
    final lastTaken = lastTakenStr != null ? DateTime.tryParse(lastTakenStr) : null;
    String? sinceLastDose;
    if (!isTaken && lastTaken != null) {
      final diff = DateTime.now().difference(lastTaken.toLocal());
      if (diff.inMinutes < 60) {
        sinceLastDose = '${diff.inMinutes}m since last dose';
      } else if (diff.inHours < 24) {
        sinceLastDose = '${diff.inHours}h since last dose';
      } else {
        sinceLastDose = '${diff.inDays}d since last dose';
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
        border: isTaken ? Border.all(color: AppColors.success, width: 2) : null,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(med.name ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            Text('${med.dosage ?? ''} · ${med.frequency ?? ''}', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            if (med.scheduleTimes?.isNotEmpty == true)
              Text('At: ${med.scheduleTimes!.join(' · ')}',
                style: TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w500)),
          ])),
          if (isLow) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: AppColors.error.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Text('LOW STOCK', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.error))),
        ]),
        const SizedBox(height: 12),
        ClipRRect(borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: total > 0 ? stock / total : 0, minHeight: 6,
            backgroundColor: AppColors.divider, color: isLow ? AppColors.error : AppColors.success)),
        const SizedBox(height: 4),
        Text('$stock doses left', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        if (sinceLastDose != null) ...[
          const SizedBox(height: 6),
          Row(children: [
            Icon(Icons.timer_outlined, size: 13, color: AppColors.error),
            const SizedBox(width: 4),
            Text(sinceLastDose, style: TextStyle(fontSize: 11, color: AppColors.error, fontWeight: FontWeight.w500)),
          ]),
        ],
        const SizedBox(height: 12),
        if (total == 0)
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: () => context.go('/pharmacy-order'),
              icon: const Icon(Icons.local_pharmacy_outlined, size: 16),
              label: const Text('Order it', style: TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.primary),
            )),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(
              onPressed: onUpdateDoses,
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Received', style: TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.success),
            )),
          ])
        else
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: onToggleTaken, icon: Icon(isTaken ? Icons.check_circle : Icons.circle_outlined, size: 16),
              label: Text(isTaken ? 'Taken' : 'Take', style: const TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(foregroundColor: isTaken ? AppColors.success : AppColors.textSecondary),
            )),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(
              onPressed: onToggleCart, icon: Icon(inCart ? Icons.remove_shopping_cart : Icons.add_shopping_cart, size: 16),
              label: Text(inCart ? 'In Cart' : 'Refill', style: const TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(foregroundColor: inCart ? AppColors.primary : AppColors.textSecondary),
            )),
          ]),
      ]),
    );
  }
}
