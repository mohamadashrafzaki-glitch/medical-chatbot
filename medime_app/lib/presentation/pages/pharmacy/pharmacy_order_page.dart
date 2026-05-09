import 'package:flutter/material.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';

class PharmacyOrderPage extends StatefulWidget {
  const PharmacyOrderPage({super.key});
  @override State<PharmacyOrderPage> createState() => _PharmacyOrderPageState();
}

class _PharmacyOrderPageState extends State<PharmacyOrderPage> {
  final _api = getIt<ApiClient>();
  List<dynamic> _pharmacies = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final res = await _api.get('/pharmacy/directory');
      setState(() { _pharmacies = res.data as List? ?? []; _loading = false; });
    } catch (_) {
      setState(() { _error = 'Failed to load pharmacies'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.t('orderMedications'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.error_outline, size: 48, color: AppColors.error),
                  const SizedBox(height: 12),
                  Text(_error!),
                  const SizedBox(height: 16),
                  ElevatedButton(onPressed: _load, child: const Text('Retry')),
                ]))
              : _pharmacies.isEmpty
                  ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.local_pharmacy_outlined, size: 64, color: AppColors.textLight),
                      const SizedBox(height: 16),
                      Text(l.t('noPharmacies'), style: const TextStyle(fontSize: 16, color: Colors.grey)),
                    ]))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _pharmacies.length,
                        itemBuilder: (_, i) => _PharmacyCard(
                          pharmacy: _pharmacies[i],
                          onOrder: () => _openOrderSheet(_pharmacies[i]),
                        ),
                      ),
                    ),
    );
  }

  void _openOrderSheet(Map<String, dynamic> pharmacy) {
    final inventory = (pharmacy['inventory'] as List? ?? [])
        .where((item) => item != null)
        .toList();

    if (inventory.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No medications available at this pharmacy')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _OrderSheet(
        pharmacy: pharmacy,
        inventory: inventory,
        api: _api,
      ),
    );
  }
}

class _PharmacyCard extends StatelessWidget {
  final Map<String, dynamic> pharmacy;
  final VoidCallback onOrder;
  const _PharmacyCard({required this.pharmacy, required this.onOrder});

  @override
  Widget build(BuildContext context) {
    final inventory = pharmacy['inventory'] as List? ?? [];
    final medCount = inventory.where((i) => i != null).length;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.local_pharmacy, color: AppColors.primary, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(pharmacy['name'] ?? 'Pharmacy',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              if (pharmacy['city'] != null)
                Text(pharmacy['city'], style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              if (pharmacy['address'] != null)
                Text(pharmacy['address'],
                  style: TextStyle(fontSize: 12, color: AppColors.textLight),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ])),
          ]),
        ),
        if (medCount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: Text('$medCount medications available',
              style: TextStyle(fontSize: 12, color: AppColors.success, fontWeight: FontWeight.w500)),
          ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: medCount > 0 ? onOrder : null,
              icon: const Icon(Icons.shopping_cart_outlined, size: 18),
              label: Text(medCount > 0 ? 'Order from this Pharmacy' : 'No stock available'),
            ),
          ),
        ),
      ]),
    );
  }
}

class _OrderSheet extends StatefulWidget {
  final Map<String, dynamic> pharmacy;
  final List inventory;
  final ApiClient api;
  const _OrderSheet({required this.pharmacy, required this.inventory, required this.api});
  @override State<_OrderSheet> createState() => _OrderSheetState();
}

class _OrderSheetState extends State<_OrderSheet> {
  final Map<String, int> _cart = {};
  bool _placing = false;

  double get _total => widget.inventory.fold(0.0, (sum, item) {
    final id = item['id']?.toString() ?? '';
    final qty = _cart[id] ?? 0;
    final price = (item['price'] ?? 0) as num;
    return sum + (price.toDouble() * qty);
  });

  Future<void> _placeOrder() async {
    final items = widget.inventory
        .where((item) => (_cart[item['id']?.toString() ?? ''] ?? 0) > 0)
        .map((item) => {
              'name': item['name'],
              'dosage': item['dosage'] ?? '',
              'quantity': _cart[item['id']?.toString() ?? ''] ?? 1,
              'price': item['price'] ?? 0,
            })
        .toList();

    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one item to your cart')));
      return;
    }

    setState(() => _placing = true);
    try {
      await widget.api.post('/pharmacy/patient-order', data: {
        'pharmacyId': widget.pharmacy['id'],
        'items': items,
      });
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order placed successfully!'), backgroundColor: Colors.green));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _placing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to place order'), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (_, ctrl) => Column(children: [
        // Handle + header
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Column(children: [
            Center(child: Container(width: 40, height: 4,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.pharmacy['name'] ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                Text('Select medications to order', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              ])),
              if (_total > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
                  child: Text('\$${_total.toStringAsFixed(2)}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ),
            ]),
            const SizedBox(height: 12),
            const Divider(height: 1),
          ]),
        ),
        // Medication list
        Expanded(child: ListView.builder(
          controller: ctrl,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          itemCount: widget.inventory.length,
          itemBuilder: (_, i) {
            final item = widget.inventory[i] as Map<String, dynamic>;
            final id = item['id']?.toString() ?? i.toString();
            final qty = _cart[id] ?? 0;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: qty > 0 ? AppColors.primary.withOpacity(0.05) : Colors.grey[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: qty > 0 ? AppColors.primary.withOpacity(0.3) : Colors.grey.shade200),
              ),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  if (item['dosage'] != null && item['dosage'].toString().isNotEmpty)
                    Text(item['dosage'].toString(), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  Text('\$${item['price'] ?? 0}', style: TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600)),
                ])),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  if (qty > 0) ...[
                    GestureDetector(
                      onTap: () => setState(() { if (qty > 1) _cart[id] = qty - 1; else _cart.remove(id); }),
                      child: Container(width: 32, height: 32,
                        decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle,
                          border: Border.all(color: AppColors.divider)),
                        child: const Icon(Icons.remove, size: 16)),
                    ),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text('$qty', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                  ],
                  GestureDetector(
                    onTap: () => setState(() => _cart[id] = qty + 1),
                    child: Container(width: 32, height: 32,
                      decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                      child: const Icon(Icons.add, color: Colors.white, size: 16)),
                  ),
                ]),
              ]),
            );
          },
        )),
        // Place order button
        Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          decoration: BoxDecoration(color: Colors.white,
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, -2))]),
          child: SafeArea(child: SizedBox(
            width: double.infinity, height: 52,
            child: ElevatedButton(
              onPressed: _placing || _cart.isEmpty ? null : _placeOrder,
              child: _placing
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text(_cart.isEmpty ? 'Select medications' : 'Place Order • \$${_total.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          )),
        ),
      ]),
    );
  }
}
