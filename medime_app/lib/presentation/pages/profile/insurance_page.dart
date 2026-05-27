import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/insurance_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../widgets/widgets.dart';

class InsurancePage extends StatelessWidget {
  const InsurancePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Column(
        children: [
          GradientHeader(
            title: 'Insurance Details',
            leading: GestureDetector(
              onTap: () => context.pop(),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.arrow_back_ios_new_rounded,
                      color: Colors.white, size: 18),
                  SizedBox(width: 4),
                  Text('Back',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<InsurancePolicyDto>>(
              future: GetIt.I<UserRepository>().getInsurance(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primary,
                      strokeWidth: 2.5,
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline_rounded,
                              color: AppColors.danger, size: 40),
                          const SizedBox(height: 12),
                          Text(
                            'Could not load insurance data',
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textLight1),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            snapshot.error.toString(),
                            style: const TextStyle(
                                fontSize: 13, color: AppColors.textLight3),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final policies = snapshot.data ?? [];

                if (policies.isEmpty) {
                  return _EmptyState(
                    onAdd: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Add insurance coming soon')),
                    ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(0, 16, 0, 32),
                  children: [
                    ...policies.map((p) => _InsuranceCard(policy: p)),
                    const SizedBox(height: 8),
                    GradientButton(
                      label: 'Add Insurance',
                      onTap: () =>
                          ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Add insurance coming soon')),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Insurance card ───────────────────────────────────────────────────────────

class _InsuranceCard extends StatelessWidget {
  final InsurancePolicyDto policy;

  const _InsuranceCard({required this.policy});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: const BoxDecoration(
              gradient: AppColors.gradientPrimary,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                const Icon(Icons.shield_outlined,
                    color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    policy.provider ?? 'Insurance Provider',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (policy.status != null)
                  _StatusChip(status: policy.status!),
              ],
            ),
          ),
          // Card body rows
          _CardRow(label: 'Policy Number', value: policy.policyNumber),
          const Divider(height: 1, indent: 16, color: AppColors.borderLight),
          _CardRow(label: 'Coverage Type', value: policy.coverageType),
          const Divider(height: 1, indent: 16, color: AppColors.borderLight),
          _CardRow(label: 'Expiry Date', value: policy.expiryDate),
        ],
      ),
    );
  }
}

class _CardRow extends StatelessWidget {
  final String label;
  final String? value;

  const _CardRow({required this.label, this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textLight3,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value ?? 'Not set',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: value != null
                    ? AppColors.textLight1
                    : AppColors.textLight3,
              ),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final isActive = status.toLowerCase() == 'active';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isActive
            ? Colors.white.withOpacity(0.25)
            : Colors.red.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

// ─── Empty state ──────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyState({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.08),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.shield_outlined,
              color: AppColors.primary, size: 40),
        ),
        const SizedBox(height: 16),
        const Text(
          'No insurance policies on file',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textLight1,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Add your insurance details to streamline\nyour medical visits.',
          style: TextStyle(fontSize: 13, color: AppColors.textLight3),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 28),
        GradientButton(
          label: 'Add Insurance',
          onTap: onAdd,
          margin: const EdgeInsets.symmetric(horizontal: 40),
        ),
      ],
    );
  }
}
