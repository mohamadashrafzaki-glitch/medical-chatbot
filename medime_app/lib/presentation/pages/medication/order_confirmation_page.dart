import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/widgets.dart';

/// Success screen shown after a refill order is placed. Reads the order
/// summary returned by `orderRefillBatch` plus the submitted items, and
/// offers "Track Order" (→ /my-orders) and "Done" (→ /medications).
class OrderConfirmationPage extends StatelessWidget {
  final String orderNumber;
  final String pharmacyName;
  final double total;

  /// Ordered lines: {name, dosage, qty, price}.
  final List<Map<String, dynamic>> items;
  final String? orderId;

  const OrderConfirmationPage({
    super.key,
    required this.orderNumber,
    required this.pharmacyName,
    required this.total,
    required this.items,
    this.orderId,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: GradientHeader(
              title: l10n.t('orderPlaced'),
              showBack: false,
              bottomPadding: 28,
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _successHero(l10n),
                const SizedBox(height: 24),
                _summaryCard(l10n),
                const SizedBox(height: 16),
                _statusCard(l10n),
                const SizedBox(height: 28),
                GradientButton(
                  label: l10n.t('trackOrder'),
                  onTap: () => context.go('/my-orders'),
                  margin: EdgeInsets.zero,
                  height: 56,
                  fontSize: 16,
                ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: () => context.go('/medications'),
                    child: Text(
                      l10n.t('done'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textLight3,
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _successHero(AppLocalizations l10n) {
    return Column(
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            color: AppColors.success.withOpacity(0.12),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check_circle, color: AppColors.success, size: 56),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.t('orderPlaced'),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textLight1),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.t('orderConfirmMsg'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: AppColors.textLight3),
        ),
      ],
    );
  }

  Widget _summaryCard(AppLocalizations l10n) {
    return AppCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (orderNumber.isNotEmpty)
            Text(
              orderNumber,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textLight1),
            ),
          if (pharmacyName.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(pharmacyName, style: const TextStyle(fontSize: 13, color: AppColors.textLight3)),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.borderLight),
          const SizedBox(height: 12),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '${item['name'] ?? ''} × ${item['quantity'] ?? item['qty'] ?? 1}',
                style: const TextStyle(fontSize: 14, color: AppColors.textLight2),
              ),
            ),
          const SizedBox(height: 6),
          const Divider(height: 1, color: AppColors.borderLight),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                '${l10n.t('total')}: ',
                style: const TextStyle(fontSize: 13, color: AppColors.textLight3),
              ),
              Text(
                total.toStringAsFixed(2),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusCard(AppLocalizations l10n) {
    return AppCard(
      variant: AppCardVariant.info,
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(Icons.schedule, color: AppColors.blue, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.t('awaitingConfirmation'),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textLight1),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.t('estimatedTime'),
                  style: const TextStyle(fontSize: 13, color: AppColors.textLight3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
