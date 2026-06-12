import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/insurance_constants.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/error_handler.dart';
import '../../../data/models/insurance_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../widgets/widgets.dart';

class InsurancePage extends StatefulWidget {
  const InsurancePage({super.key});

  @override
  State<InsurancePage> createState() => _InsurancePageState();
}

class _InsurancePageState extends State<InsurancePage> {
  late Future<List<InsurancePolicyDto>> _future;

  @override
  void initState() {
    super.initState();
    _future = GetIt.I<UserRepository>().getInsurance();
  }

  void _reload() {
    setState(() {
      _future = GetIt.I<UserRepository>().getInsurance();
    });
  }

  Future<void> _showEditSheet(InsurancePolicyDto policy) async {
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _InsuranceEditSheet(
        policy: policy,
        repo: GetIt.I<UserRepository>(),
      ),
    );
    if (updated == true) _reload();
  }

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
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.arrow_back_ios_new_rounded,
                      color: Colors.white, size: 18),
                  const SizedBox(width: 4),
                  Text(AppLocalizations.of(context).t('back'),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<InsurancePolicyDto>>(
              future: _future,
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
                          const Text(
                            'Could not load insurance data',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textLight1),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            friendlyError(snapshot.error),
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
                    ...policies.map(
                      (p) => _InsuranceCard(
                        policy: p,
                        onEdit: () => _showEditSheet(p),
                      ),
                    ),
                    const SizedBox(height: 8),
                    GradientButton(
                      label: AppLocalizations.of(context).t('addInsurance'),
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
  final VoidCallback onEdit;

  const _InsuranceCard({required this.policy, required this.onEdit});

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
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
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
                if (policy.status != null) ...[
                  _StatusChip(status: policy.status!),
                  const SizedBox(width: 8),
                ],
                GestureDetector(
                  onTap: onEdit,
                  child: const Icon(Icons.edit_outlined,
                      color: Colors.white, size: 18),
                ),
              ],
            ),
          ),
          // Card body rows
          _CardRow(
            label: AppLocalizations.of(context).t('memberId'),
            value: policy.policyNumber,
          ),
          const Divider(height: 1, indent: 16, color: AppColors.borderLight),
          _CardRow(
            label: AppLocalizations.of(context).t('coverage'),
            value: policy.coveragePercentage != null
                ? '${policy.coveragePercentage}%'
                : null,
          ),
          const Divider(height: 1, indent: 16, color: AppColors.borderLight),
          _CardRow(
            label: AppLocalizations.of(context).t('expiryDate'),
            value: policy.expiryDate,
          ),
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

// ─── Edit bottom sheet ────────────────────────────────────────────────────────

class _InsuranceEditSheet extends StatefulWidget {
  final InsurancePolicyDto policy;
  final UserRepository repo;

  const _InsuranceEditSheet({required this.policy, required this.repo});

  @override
  State<_InsuranceEditSheet> createState() => _InsuranceEditSheetState();
}

class _InsuranceEditSheetState extends State<_InsuranceEditSheet> {
  late final TextEditingController _providerCtrl;
  late final TextEditingController _memberIdCtrl;
  late final TextEditingController _coverageCtrl;
  String? _selectedProvider;
  bool _isOtherProvider = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _providerCtrl = TextEditingController();
    final currentProvider = widget.policy.provider;
    if (currentProvider != null && currentProvider.isNotEmpty) {
      if (kInsuranceProviders.contains(currentProvider)) {
        _selectedProvider = currentProvider;
        _isOtherProvider = false;
      } else {
        _selectedProvider = 'Other';
        _isOtherProvider = true;
        _providerCtrl.text = currentProvider;
      }
    }
    _memberIdCtrl =
        TextEditingController(text: widget.policy.policyNumber ?? '');
    _coverageCtrl =
        TextEditingController(text: widget.policy.coveragePercentage ?? '');
  }

  @override
  void dispose() {
    _providerCtrl.dispose();
    _memberIdCtrl.dispose();
    _coverageCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (widget.policy.id == null) {
      setState(() => _error = 'Cannot update: insurance record ID missing.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.repo.updateInsurance(widget.policy.id!, {
        if (_isOtherProvider ? _providerCtrl.text.trim().isNotEmpty : _selectedProvider != null)
          'provider': _isOtherProvider ? _providerCtrl.text.trim() : (_selectedProvider ?? ''),
        if (_memberIdCtrl.text.trim().isNotEmpty)
          'memberId': _memberIdCtrl.text.trim(),
        if (_coverageCtrl.text.trim().isNotEmpty)
          'coveragePercentage':
              double.tryParse(_coverageCtrl.text.trim()) ?? 0,
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() {
        _error = friendlyError(e);
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.bgLight,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Edit Insurance',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textLight1,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => Navigator.of(context).pop(false),
                child: const Icon(Icons.close_rounded,
                    color: AppColors.textLight3, size: 22),
              ),
            ],
          ),
          const SizedBox(height: 20),
          StatefulBuilder(
            builder: (context, setFieldState) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).t('provider'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textLight3,
                  ),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _selectedProvider,
                  hint: const Text('Select provider'),
                  isExpanded: true,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: AppColors.bgLight,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.borderLight)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.borderLight)),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.primary, width: 2)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                    constraints: const BoxConstraints(minHeight: 48),
                  ),
                  items: kInsuranceProviders
                      .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                      .toList(),
                  onChanged: (v) {
                    setFieldState(() {
                      _selectedProvider = v;
                      _isOtherProvider = v == 'Other';
                      if (!_isOtherProvider) _providerCtrl.clear();
                    });
                  },
                ),
                if (_isOtherProvider) ...[
                  const SizedBox(height: 8),
                  _SheetField(
                    label: 'Provider name',
                    controller: _providerCtrl,
                    hint: 'Enter provider name',
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          _SheetField(
            label: AppLocalizations.of(context).t('memberId'),
            controller: _memberIdCtrl,
            hint: 'e.g. BC-99882',
          ),
          const SizedBox(height: 12),
          _SheetField(
            label: 'Coverage %',
            controller: _coverageCtrl,
            hint: '0–100',
            keyboard: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(fontSize: 13, color: AppColors.danger),
            ),
          ],
          const SizedBox(height: 20),
          GradientButton(
            label: _saving
                ? AppLocalizations.of(context).t('saving')
                : AppLocalizations.of(context).t('saveChanges'),
            onTap: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}

class _SheetField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType keyboard;
  final List<TextInputFormatter>? inputFormatters;

  const _SheetField({
    required this.label,
    required this.controller,
    this.hint,
    this.keyboard = TextInputType.text,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textLight3,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboard,
          inputFormatters: inputFormatters,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.textLight1,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle:
                const TextStyle(fontSize: 14, color: AppColors.textLight3),
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide:
                  const BorderSide(color: AppColors.borderLight),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide:
                  const BorderSide(color: AppColors.borderLight),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide:
                  const BorderSide(color: AppColors.primary, width: 1.5),
            ),
          ),
        ),
      ],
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
          label: AppLocalizations.of(context).t('addInsurance'),
          onTap: onAdd,
          margin: const EdgeInsets.symmetric(horizontal: 40),
        ),
      ],
    );
  }
}
