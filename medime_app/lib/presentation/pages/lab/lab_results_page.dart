import 'package:flutter/material.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';

class LabResultsPage extends StatefulWidget {
  const LabResultsPage({super.key});
  @override State<LabResultsPage> createState() => _LabResultsPageState();
}

class _LabResultsPageState extends State<LabResultsPage> with SingleTickerProviderStateMixin {
  final _api = getIt<ApiClient>();
  List<dynamic> _results = [];
  List<dynamic> _orders  = [];
  List<dynamic> _labs    = [];
  bool _loading = true;
  String? _error;
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override void dispose() { _tabs.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final futures = await Future.wait([
        _api.get('/lab/my-results'),
        _api.get('/lab/my-orders'),
        _api.get('/lab/directory'),
      ]);
      setState(() {
        _results = futures[0].data as List? ?? [];
        _orders  = futures[1].data as List? ?? [];
        _labs    = futures[2].data as List? ?? [];
        _loading = false;
      });
    } catch (_) {
      setState(() { _error = 'Failed to load lab data'; _loading = false; });
    }
  }

  Color _flagColor(String? flag) {
    switch (flag?.toLowerCase()) {
      case 'critical':
      case 'high': return Colors.red;
      case 'low':  return Colors.orange;
      default:     return Colors.green;
    }
  }

  IconData _flagIcon(String? flag) {
    switch (flag?.toLowerCase()) {
      case 'critical':
      case 'high': return Icons.arrow_upward_rounded;
      case 'low':  return Icons.arrow_downward_rounded;
      default:     return Icons.check_circle_outline;
    }
  }

  Color _statusColor(String? s) {
    switch (s) {
      case 'pending':          return Colors.orange;
      case 'sample_collected': return Colors.blue;
      case 'processing':       return Colors.indigo;
      case 'results_ready':    return Colors.teal;
      case 'delivered':        return Colors.green;
      case 'cancelled':        return Colors.red;
      default:                 return Colors.grey;
    }
  }

  String _statusLabel(String? s) {
    switch (s) {
      case 'pending':          return 'Pending';
      case 'sample_collected': return 'Sample Collected';
      case 'processing':       return 'Processing';
      case 'results_ready':    return 'Results Ready';
      case 'delivered':        return 'Delivered';
      case 'cancelled':        return 'Cancelled';
      default:                 return s ?? '—';
    }
  }

  void _showDetail(Map<String, dynamic> result) {
    final items = result['items'] as List? ?? [];
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6, maxChildSize: 0.92, minChildSize: 0.4, expand: false,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Center(child: Container(width: 40, height: 4,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            Text(result['lab_name'] ?? 'Lab Result',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Order #${result['order_number'] ?? ''}',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            if (result['released_at'] != null)
              Text('Released: ${DateTime.tryParse(result['released_at'])?.toLocal().toString().substring(0, 10) ?? ''}',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            if (items.isEmpty)
              const Padding(padding: EdgeInsets.all(24),
                child: Center(child: Text('No detailed results available.')))
            else
              ...items.map((item) {
                final m = item as Map<String, dynamic>;
                final flag = m['flag'] as String?;
                final fc = _flagColor(flag);
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: fc.withOpacity(0.07),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: fc.withOpacity(0.25)),
                  ),
                  child: Row(children: [
                    Icon(_flagIcon(flag), color: fc, size: 22),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text((m['testName'] ?? m['test_name'] ?? '').toString(),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      const SizedBox(height: 4),
                      Row(children: [
                        Text('${m['value'] ?? 'N/A'} ${m['unit'] ?? ''}',
                          style: TextStyle(color: fc, fontWeight: FontWeight.w700, fontSize: 15)),
                        if ((m['referenceRange'] ?? m['reference_range']) != null) ...[
                          const SizedBox(width: 8),
                          Text('(ref: ${m['referenceRange'] ?? m['reference_range']})',
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                        ],
                      ]),
                      if (flag != null && flag != 'normal')
                        Container(
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: fc, borderRadius: BorderRadius.circular(8)),
                          child: Text(flag.toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                        ),
                    ])),
                  ]),
                );
              }),
          ],
        ),
      ),
    );
  }

  Future<void> _changeLabDialog(Map<String, dynamic> order) async {
    if (_labs.isEmpty) return;
    String? selected;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Choose a Different Lab'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: _labs.map((lab) {
                final l = lab as Map<String, dynamic>;
                final isCurrent = l['id'] == order['lab_id'];
                return RadioListTile<String>(
                  title: Text(l['name'] ?? ''),
                  subtitle: Text(l['city'] ?? '', style: const TextStyle(fontSize: 12)),
                  value: l['id'] as String,
                  groupValue: selected ?? (isCurrent ? l['id'] as String : null),
                  onChanged: (v) => setS(() => selected = v),
                );
              }).toList(),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: selected == null || selected == order['lab_id']
                  ? null
                  : () async {
                      Navigator.pop(ctx);
                      try {
                        await _api.put('/lab/my-orders/${order['id']}/change-lab',
                            data: {'labId': selected});
                        _load();
                      } catch (_) {
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Failed to change lab')));
                      }
                    },
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
  }

  void _showOrderDetail(Map<String, dynamic> o) {
    final status  = o['status'] as String?;
    final sc      = _statusColor(status);
    final items   = o['items'] as List? ?? [];
    final testNames = items
        .map((t) => (t as Map)['test_name'] ?? t['name'] ?? '')
        .where((s) => s.toString().isNotEmpty)
        .toList();
    final date = o['created_at'] != null
        ? DateTime.tryParse(o['created_at'].toString())?.toLocal().toString().substring(0, 10) ?? ''
        : '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.55, maxChildSize: 0.92, minChildSize: 0.4, expand: false,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Center(child: Container(width: 40, height: 4,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: Text(o['lab_name'] ?? 'Lab Order',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
              if (status == 'pending')
                TextButton.icon(
                  onPressed: () { Navigator.pop(context); _changeLabDialog(o); },
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Change Lab', style: TextStyle(fontSize: 13)),
                ),
            ]),
            const SizedBox(height: 4),
            Text('Order #${o['order_number'] ?? ''}',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            if (date.isNotEmpty) Text('Created: $date',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(color: sc.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
              child: Text(_statusLabel(status),
                style: TextStyle(color: sc, fontSize: 13, fontWeight: FontWeight.w700))),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            const Text('Tests Requested', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            if (testNames.isEmpty)
              Text('No tests listed.', style: TextStyle(color: AppColors.textSecondary))
            else
              ...testNames.map((t) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(children: [
                  const Icon(Icons.fiber_manual_record, size: 8, color: Colors.teal),
                  const SizedBox(width: 8),
                  Text(t.toString(), style: const TextStyle(fontSize: 14)),
                ]),
              )),
            if ((o['notes'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 16),
              const Text('Notes', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(o['notes'] as String, style: TextStyle(color: AppColors.textSecondary)),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final pendingOrders = _orders.where((o) {
      final s = o['status'] as String? ?? '';
      return !['delivered', 'cancelled'].contains(s);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('labResults')),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _load)],
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(text: 'Results${_results.isNotEmpty ? " (${_results.length})" : ""}'),
            Tab(text: 'Pending${pendingOrders.isNotEmpty ? " (${pendingOrders.length})" : ""}'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.error_outline, size: 48, color: AppColors.error),
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(fontSize: 16)),
                  const SizedBox(height: 16),
                  ElevatedButton(onPressed: _load, child: const Text('Retry')),
                ]))
              : TabBarView(
                  controller: _tabs,
                  children: [
                    // ── Tab 1: Released Results ──
                    _results.isEmpty
                        ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.science_outlined, size: 64, color: Colors.teal.withOpacity(0.35)),
                            const SizedBox(height: 16),
                            const Text('No lab results yet.', style: TextStyle(fontSize: 16, color: Colors.grey)),
                            const SizedBox(height: 8),
                            const Text('Results released by your lab will appear here.',
                              style: TextStyle(fontSize: 13, color: Colors.grey), textAlign: TextAlign.center),
                          ]))
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _results.length,
                              itemBuilder: (_, i) {
                                final r = _results[i] as Map<String, dynamic>;
                                final date = r['released_at'] != null
                                    ? DateTime.tryParse(r['released_at'])?.toLocal().toString().substring(0, 10) ?? ''
                                    : '';
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.all(16),
                                    leading: Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(color: Colors.teal.withOpacity(0.12), shape: BoxShape.circle),
                                      child: const Icon(Icons.science, color: Colors.teal)),
                                    title: Text(r['lab_name'] ?? 'Lab Result',
                                      style: const TextStyle(fontWeight: FontWeight.w600)),
                                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      const SizedBox(height: 4),
                                      Text('Order #${r['order_number'] ?? ''}',
                                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                                      if (date.isNotEmpty) Text(date,
                                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                                    ]),
                                    trailing: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(color: Colors.teal.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                                      child: const Text('Released',
                                        style: TextStyle(color: Colors.teal, fontSize: 12, fontWeight: FontWeight.w600))),
                                    onTap: () => _showDetail(r),
                                  ),
                                );
                              },
                            ),
                          ),

                    // ── Tab 2: Pending Orders ──
                    pendingOrders.isEmpty
                        ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.check_circle_outline, size: 64, color: Colors.green.withOpacity(0.35)),
                            const SizedBox(height: 16),
                            const Text('No pending lab tests.', style: TextStyle(fontSize: 16, color: Colors.grey)),
                          ]))
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: pendingOrders.length,
                              itemBuilder: (_, i) {
                                final o = pendingOrders[i] as Map<String, dynamic>;
                                final status = o['status'] as String?;
                                final sc = _statusColor(status);
                                final items = o['items'] as List? ?? [];
                                final testNames = items
                                    .map((t) => (t as Map)['test_name'] ?? (t)['name'] ?? '')
                                    .where((s) => s.toString().isNotEmpty)
                                    .join(', ');
                                final date = o['created_at'] != null
                                    ? DateTime.tryParse(o['created_at'].toString())?.toLocal().toString().substring(0, 10) ?? ''
                                    : '';
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => _showOrderDetail(o),
                                    child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Row(children: [
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(color: sc.withOpacity(0.12), shape: BoxShape.circle),
                                        child: Icon(Icons.biotech_outlined, color: sc, size: 22)),
                                      const SizedBox(width: 14),
                                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(o['lab_name'] ?? 'Lab', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                                        const SizedBox(height: 3),
                                        Text('Order #${o['order_number'] ?? '—'}',
                                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                                        if (testNames.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(testNames,
                                            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                                            maxLines: 2, overflow: TextOverflow.ellipsis),
                                        ],
                                        if (date.isNotEmpty) Text(date,
                                          style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                                      ])),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(color: sc.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                                        child: Text(_statusLabel(status),
                                          style: TextStyle(color: sc, fontSize: 11, fontWeight: FontWeight.w700))),
                                    ]),
                                  ),
                                  ),
                                );
                              },
                            ),
                          ),
                  ],
                ),
    );
  }
}
