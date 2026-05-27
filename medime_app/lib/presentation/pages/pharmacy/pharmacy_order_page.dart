import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/medication_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/pharmacy/pharmacy_bloc.dart';
import '../../widgets/widgets.dart';

class PharmacyOrderPage extends StatelessWidget {
  const PharmacyOrderPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PharmacyBloc(GetIt.I<MedicationRepository>())
        ..add(LoadRefillableMedications()),
      child: const _PharmacyOrderView(),
    );
  }
}

class _PharmacyOrderView extends StatefulWidget {
  const _PharmacyOrderView();

  @override
  State<_PharmacyOrderView> createState() =>
      _PharmacyOrderViewState();
}

class _PharmacyOrderViewState extends State<_PharmacyOrderView> {
  final TextEditingController _searchController =
      TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: BlocBuilder<PharmacyBloc, PharmacyState>(
        builder: (context, state) {
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: GradientHeader(
                    title: 'Pharmacy Orders',
                    bottomPadding: 20),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                    20, 20, 20, 32),
                sliver: SliverList(
                  delegate: SliverChildListDelegate(
                    _buildBody(context, state),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildBody(
      BuildContext context, PharmacyState state) {
    return [
      // Search bar
      Container(
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderLight),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 6,
                offset: const Offset(0, 2))
          ],
        ),
        child: TextField(
          controller: _searchController,
          decoration: const InputDecoration(
            hintText: 'Search medications...',
            hintStyle: TextStyle(
                color: AppColors.textLight3, fontSize: 14),
            prefixIcon: Icon(Icons.search,
                color: AppColors.textLight3, size: 20),
            border: InputBorder.none,
            contentPadding:
                EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
      const SizedBox(height: 20),

      if (state is PharmacyLoading)
        const Center(
            child: Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: CircularProgressIndicator(),
        ))
      else if (state is PharmacyError)
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                Text(state.message,
                    style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 14),
                    textAlign: TextAlign.center),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => context
                      .read<PharmacyBloc>()
                      .add(LoadRefillableMedications()),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        )
      else if (state is PharmacyLoaded) ...[
        if (state.medications.isEmpty)
          _EmptyState()
        else ...[
          _RefillHeader(count: state.medications.length),
          const SizedBox(height: 12),
          ...state.medications.map(
            (med) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _MedicationRefillCard(medication: med),
            ),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(
                    content:
                        Text('Opening pharmacy locator...'))),
            child: Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                gradient: AppColors.gradientPrimary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.location_on,
                        color: Colors.white, size: 18),
                    SizedBox(width: 8),
                    Text('Find Nearby Pharmacy',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 15)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    ];
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: const Column(
        children: [
          Icon(Icons.medication_outlined,
              size: 56, color: AppColors.textLight3),
          SizedBox(height: 16),
          Text(
            'All medications are well-stocked',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textLight2),
          ),
          SizedBox(height: 6),
          Text(
            'No refills needed right now.',
            style: TextStyle(
                fontSize: 13, color: AppColors.textLight3),
          ),
        ],
      ),
    );
  }
}

class _RefillHeader extends StatelessWidget {
  final int count;
  const _RefillHeader({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.danger.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border:
            Border.all(color: AppColors.danger.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: AppColors.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$count medication${count == 1 ? '' : 's'} running low — refill soon',
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}

class _MedicationRefillCard extends StatelessWidget {
  final MedicationDto medication;
  const _MedicationRefillCard({required this.medication});

  @override
  Widget build(BuildContext context) {
    final name = medication.name ?? 'Medication';
    final dosage = medication.dosage ?? '';
    final stock = medication.stockDoses ?? 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, 3))
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.medication,
                color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textLight1)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    if (dosage.isNotEmpty) ...[
                      Text(dosage,
                          style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textLight3)),
                      const Text(' · ',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textLight3)),
                    ],
                    Text('$stock doses remaining',
                        style: TextStyle(
                            fontSize: 12,
                            color: stock <= 5
                                ? AppColors.danger
                                : AppColors.textLight3,
                            fontWeight: stock <= 5
                                ? FontWeight.w600
                                : FontWeight.normal)),
                  ],
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(
                    content: Text('Requesting refill for $name'))),
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                gradient: AppColors.gradientPrimary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text('Refill',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }
}
