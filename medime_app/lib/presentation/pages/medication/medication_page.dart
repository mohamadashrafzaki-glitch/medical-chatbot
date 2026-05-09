import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/repositories/auth_repository.dart';

class MedicationPage extends StatefulWidget {
  const MedicationPage({super.key});
  @override State<MedicationPage> createState() => _MedicationPageState();
}

class _MedicationPageState extends State<MedicationPage> {
  final _medRepo = getIt<MedicationRepository>();
  List _meds = [];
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
          itemBuilder: (_, i) => _MedCard(med: _meds[i], inCart: _cart.contains(_meds[i]['name']),
            onToggleTaken: () async { await _medRepo.toggleTaken(_meds[i]['id']); _load(); },
            onToggleCart: () => setState(() {
              _cart.contains(_meds[i]['name']) ? _cart.remove(_meds[i]['name']) : _cart.add(_meds[i]['name']);
            }),
          )),
    );
  }

  Future<void> _showAddMedDialog() async {
    final nameC = TextEditingController();
    final dosageC = TextEditingController();
    final freqC = TextEditingController();
    final totalC = TextEditingController(text: '30');
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Medication'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Medication Name')),
          const SizedBox(height: 12),
          TextField(controller: dosageC, decoration: const InputDecoration(labelText: 'Dosage (e.g. 500mg)')),
          const SizedBox(height: 12),
          TextField(controller: freqC, decoration: const InputDecoration(labelText: 'Frequency (e.g. Once daily)')),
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
                await _medRepo.addMedication({
                  'name': nameC.text.trim(),
                  'dosage': dosageC.text.trim(),
                  'frequency': freqC.text.trim(),
                  'totalDoses': total,
                  'stockDoses': total,
                });
                _load();
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Failed to add medication: $e'), backgroundColor: Colors.red));
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    // Controllers are local to this call; GC handles cleanup after dialog exit animation completes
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
  final Map<String, dynamic> med;
  final bool inCart;
  final VoidCallback onToggleTaken, onToggleCart;
  const _MedCard({required this.med, required this.inCart, required this.onToggleTaken, required this.onToggleCart});

  @override
  Widget build(BuildContext context) {
    final stock = med['stock_doses'] ?? 0;
    final total = med['total_doses'] ?? 1;
    final isLow = stock < (total * 0.2);
    final isTaken = med['is_taken'] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
        border: isTaken ? Border.all(color: AppColors.success, width: 2) : null,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(med['name'] ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            Text('${med['dosage'] ?? ''} · ${med['frequency'] ?? ''}', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          ])),
          if (isLow) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: AppColors.error.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Text('LOW STOCK', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.error))),
        ]),
        const SizedBox(height: 12),
        // Stock bar
        ClipRRect(borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: total > 0 ? stock / total : 0, minHeight: 6,
            backgroundColor: AppColors.divider, color: isLow ? AppColors.error : AppColors.success)),
        const SizedBox(height: 4),
        Text('$stock doses left', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        const SizedBox(height: 12),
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
