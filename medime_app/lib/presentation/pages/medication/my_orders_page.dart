import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/socket_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/error_parser.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../widgets/widgets.dart';

/// Patient order-history / tracking view. Reads GET /api/pharmacy/my-orders and
/// lists each order with its number, items (name × qty), total and status.
/// Refreshes on the Socket.IO `refill_update` event and on pull-to-refresh.
class MyOrdersPage extends StatefulWidget {
  const MyOrdersPage({super.key});

  @override
  State<MyOrdersPage> createState() => _MyOrdersPageState();
}

class _MyOrdersPageState extends State<MyOrdersPage> {
  final MedicationRepository _repo = GetIt.I<MedicationRepository>();
  final SocketService _socket = getIt<SocketService>();

  List<Map<String, dynamic>> _orders = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _socket.on('refill_update', _onRefillUpdate);
  }

  @override
  void dispose() {
    _socket.off('refill_update');
    super.dispose();
  }

  void _onRefillUpdate(dynamic _) {
    if (mounted) _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        if (_orders.isEmpty) _loading = true;
        _error = null;
      });
    }
    try {
      final rows = await _repo.getMyOrders();
      if (!mounted) return;
      setState(() {
        _orders = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = parseApiError(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Column(
        children: [
          GradientHeader(title: l10n.t('myOrders')),
          Expanded(child: _buildBody(l10n)),
        ],
      ),
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return AppErrorView(message: _error!, onRetry: _load);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: _orders.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: 400,
                  child: Center(
                    child: Text(
                      l10n.t('noOrdersYet'),
                      style: const TextStyle(fontSize: 15, color: AppColors.textLight2),
                    ),
                  ),
                ),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              itemCount: _orders.length,
              itemBuilder: (_, i) => _OrderCard(order: _orders[i]),
            ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Map<String, dynamic> order;
  const _OrderCard({required this.order});

  (String, BadgeType) _status(AppLocalizations l10n) {
    final raw = (order['status'] ?? 'pending').toString().toLowerCase();
    switch (raw) {
      case 'confirmed':
        return (l10n.t('orderStatusConfirmed'), BadgeType.info);
      case 'processing':
        return (l10n.t('orderStatusProcessing'), BadgeType.warning);
      case 'ready':
        return (l10n.t('orderStatusReady'), BadgeType.success);
      case 'delivered':
        return (l10n.t('orderStatusDelivered'), BadgeType.success);
      case 'cancelled':
        return (l10n.t('orderStatusCancelled'), BadgeType.danger);
      default:
        return (l10n.t('orderStatusPending'), BadgeType.pending);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (statusLabel, statusType) = _status(l10n);
    final items = (order['items'] as List?) ?? const [];
    final orderNumber = (order['order_number'] ?? '').toString();
    final pharmacy = (order['pharmacy_name'] ?? '').toString();
    // Postgres NUMERIC comes back as a String via the pg driver — never `as num`.
    final total = num.tryParse('${order['total'] ?? ''}')?.toDouble() ?? 0;

    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  orderNumber,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textLight1),
                ),
              ),
              StatusBadge(label: statusLabel, type: statusType),
            ],
          ),
          if (pharmacy.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(pharmacy, style: const TextStyle(fontSize: 13, color: AppColors.textLight3)),
          ],
          const SizedBox(height: 10),
          const Divider(height: 1, color: AppColors.borderLight),
          const SizedBox(height: 10),
          for (final item in items)
            if (item is Map)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${item['name'] ?? ''} × ${item['qty'] ?? 1}',
                  style: const TextStyle(fontSize: 14, color: AppColors.textLight2),
                ),
              ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '${l10n.t('total')}: ',
                style: const TextStyle(fontSize: 13, color: AppColors.textLight3),
              ),
              Text(
                total.toStringAsFixed(2),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
