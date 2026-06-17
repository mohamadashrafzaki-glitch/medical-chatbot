import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/constants/profile_constants.dart';
import '../../../blocs/auth/auth_bloc.dart';
import '../../../widgets/widgets.dart';

class RegisterClinicalPage extends StatefulWidget {
  final Map<String, dynamic> registrationData;

  const RegisterClinicalPage({super.key, required this.registrationData});

  @override
  State<RegisterClinicalPage> createState() => _RegisterClinicalPageState();
}

class _RegisterClinicalPageState extends State<RegisterClinicalPage> {
  static const _bloodTypes = ['A+', 'A-', 'B+', 'B-', 'O+', 'O-', 'AB+', 'AB-'];
  static const _defaultConditions = ['Diabetes', 'Hypertension', 'Asthma', 'Heart Disease'];
  static const _defaultAllergies = ['Penicillin', 'Aspirin', 'Latex', 'Nuts'];

  String? _selectedBloodType;
  final Set<String> _selectedConditions = {};
  final Set<String> _selectedAllergies = {};
  final List<String> _conditions = List.from(_defaultConditions);
  final List<String> _allergies = List.from(_defaultAllergies);
  bool _consent1 = true;
  bool _consent2 = true;

  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  String? _selectedOccupation;
  String _heightUnit = 'cm';
  String _weightUnit = 'kg';

  @override
  void dispose() {
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  void _complete() {
    if (!_consent1 || !_consent2) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Please accept both consent checkboxes.'),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
      return;
    }

    // Backend persists chronic_diseases / allergies_encrypted from comma-joined
    // strings (allergies is read as a String, not a List). Keep them flat.
    final data = Map<String, dynamic>.from(widget.registrationData)
      ..addAll({
        'bloodType': _selectedBloodType,
        'chronicDiseases': _selectedConditions.join(', '),
        'allergies': _selectedAllergies.join(', '),
        'height': _heightController.text.trim(),
        'heightUnit': _heightUnit,
        'weight': _weightController.text.trim(),
        'weightUnit': _weightUnit,
        'occupation': _selectedOccupation ?? '',
      });

    GetIt.I<AuthBloc>().add(RegisterRequested(data));
  }

  void _addCondition() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Condition'),
        content: TextField(
            controller: ctrl,
            autofocus: true,
            style: const TextStyle(color: AppColors.textLight1),
            decoration: const InputDecoration(
                hintText: 'e.g. Epilepsy',
                hintStyle: TextStyle(color: AppColors.textLight3))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final v = ctrl.text.trim();
              if (v.isNotEmpty) {
                setState(() {
                  _conditions.add(v);
                  _selectedConditions.add(v);
                });
              }
              Navigator.pop(context);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _addAllergy() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Allergy'),
        content: TextField(
            controller: ctrl,
            autofocus: true,
            style: const TextStyle(color: AppColors.textLight1),
            decoration: const InputDecoration(
                hintText: 'e.g. Sulfa drugs',
                hintStyle: TextStyle(color: AppColors.textLight3))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final v = ctrl.text.trim();
              if (v.isNotEmpty) {
                setState(() {
                  _allergies.add(v);
                  _selectedAllergies.add(v);
                });
              }
              Navigator.pop(context);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Widget _bloodChip(String type) {
    final selected = _selectedBloodType == type;
    return GestureDetector(
      onTap: () => setState(() => _selectedBloodType = selected ? null : type),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(right: 8, bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withOpacity(0.1) : AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.borderLight,
            width: selected ? 2 : 1.5,
          ),
        ),
        child: Text(
          type,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.primary : AppColors.textLight2,
          ),
        ),
      ),
    );
  }

  Widget _conditionChip(String label) {
    final selected = _selectedConditions.contains(label);
    return GestureDetector(
      onTap: () => setState(
          () => selected ? _selectedConditions.remove(label) : _selectedConditions.add(label)),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(right: 8, bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withOpacity(0.1) : AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.borderLight,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.primary : AppColors.textLight2,
          ),
        ),
      ),
    );
  }

  Widget _allergyChip(String label) {
    final selected = _selectedAllergies.contains(label);
    return GestureDetector(
      onTap: () => setState(
          () => selected ? _selectedAllergies.remove(label) : _selectedAllergies.add(label)),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(right: 8, bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.danger.withOpacity(0.1) : AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.danger : AppColors.borderLight,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.danger : AppColors.textLight2,
          ),
        ),
      ),
    );
  }

  Widget _unitToggle({
    required String currentUnit,
    required List<String> units,
    required ValueChanged<int> onPressed,
  }) {
    return ToggleButtons(
      isSelected: units.map((u) => u == currentUnit).toList(),
      onPressed: onPressed,
      borderRadius: BorderRadius.circular(10),
      selectedColor: Colors.white,
      fillColor: AppColors.primary,
      color: AppColors.textLight2,
      borderColor: AppColors.borderLight,
      selectedBorderColor: AppColors.primary,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      children: units.map((u) => Text(u)).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final topPad = MediaQuery.of(context).padding.top;

    return BlocListener<AuthBloc, AuthState>(
      bloc: GetIt.I<AuthBloc>(),
      listener: (context, state) {
        if (state is Authenticated) {
          final firstName =
              (widget.registrationData['firstName'] as String?) ?? 'there';
          context.go('/register/complete', extra: {'firstName': firstName});
        } else if (state is EmailVerificationRequired) {
          context.go('/register/verify', extra: {
            ...widget.registrationData,
            'email': state.email,
          });
        } else if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(state.message),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ));
        }
      },
      child: BlocBuilder<AuthBloc, AuthState>(
        bloc: GetIt.I<AuthBloc>(),
        builder: (context, state) {
          final loading = state is AuthLoading;
          return Scaffold(
            backgroundColor: AppColors.bgLight,
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Gradient header ───────────────────────────────────────
                  Container(
                    decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
                    padding: EdgeInsets.fromLTRB(20, topPad + 16, 20, 36),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: () => context.go('/register/address',
                              extra: widget.registrationData),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.arrow_back_rounded,
                                color: Colors.white, size: 20),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.t('healthProfile'),
                          style: const TextStyle(
                              fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.t('optionalHelpsYourDoctors'),
                          style: const TextStyle(fontSize: 14, color: Colors.white70),
                        ),
                        const SizedBox(height: 16),
                        Row(children: [
                          Text(l10n.t('step4of4'),
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white)),
                          const SizedBox(width: 8),
                          Text('· ${l10n.t('healthProfile')}',
                              style: const TextStyle(fontSize: 13, color: Colors.white70)),
                        ]),
                        const SizedBox(height: 10),
                        Row(
                          children: List.generate(
                            4,
                            (i) => Expanded(
                              child: Container(
                                height: 4,
                                margin: EdgeInsetsDirectional.only(end: i < 3 ? 4 : 0),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // ── White card ────────────────────────────────────────────
                  Transform.translate(
                    offset: const Offset(0, -16),
                    child: Container(
                      decoration: const BoxDecoration(
                        color: AppColors.surfaceLight,
                        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 20),
                          // Encryption banner
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                            child: Container(
                              decoration: BoxDecoration(
                                color: AppColors.teal.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.teal.withOpacity(0.3)),
                              ),
                              padding: const EdgeInsets.all(14),
                              child: const Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.lock_outline_rounded,
                                      color: AppColors.primary, size: 18),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Clinical data is encrypted with AES-256 and only accessible to your authorized healthcare providers.',
                                      style: TextStyle(
                                          fontSize: 13, color: AppColors.primary, height: 1.5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Blood type
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l10n.t('bloodType'),
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textLight1)),
                                const SizedBox(height: 10),
                                Wrap(children: _bloodTypes.map(_bloodChip).toList()),
                              ],
                            ),
                          ),

                          // Height
                          const Divider(
                              color: AppColors.borderLight, height: 1, indent: 20, endIndent: 20),
                          const SizedBox(height: 16),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l10n.t('height'),
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textLight1)),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: _heightController,
                                        keyboardType: TextInputType.number,
                                        style: const TextStyle(
                                            fontSize: 16, color: AppColors.textLight1),
                                        decoration: InputDecoration(
                                          hintText: _heightUnit == 'cm' ? '170' : '5\'11"',
                                          hintStyle: const TextStyle(
                                              fontSize: 16, color: AppColors.textLight3),
                                          filled: true,
                                          fillColor: AppColors.surfaceLight,
                                          border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(12),
                                              borderSide: const BorderSide(
                                                  color: AppColors.borderLight, width: 1.5)),
                                          enabledBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(12),
                                              borderSide: const BorderSide(
                                                  color: AppColors.borderLight, width: 1.5)),
                                          focusedBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(12),
                                              borderSide: const BorderSide(
                                                  color: AppColors.primary, width: 2)),
                                          contentPadding: const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 0),
                                          constraints: const BoxConstraints(minHeight: 56),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    _unitToggle(
                                      currentUnit: _heightUnit,
                                      units: const ['cm', 'ft'],
                                      onPressed: (i) =>
                                          setState(() => _heightUnit = i == 0 ? 'cm' : 'ft'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // Weight
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l10n.t('weight'),
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textLight1)),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: _weightController,
                                        keyboardType: TextInputType.number,
                                        style: const TextStyle(
                                            fontSize: 16, color: AppColors.textLight1),
                                        decoration: InputDecoration(
                                          hintText: _weightUnit == 'kg' ? '70' : '154',
                                          hintStyle: const TextStyle(
                                              fontSize: 16, color: AppColors.textLight3),
                                          filled: true,
                                          fillColor: AppColors.surfaceLight,
                                          border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(12),
                                              borderSide: const BorderSide(
                                                  color: AppColors.borderLight, width: 1.5)),
                                          enabledBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(12),
                                              borderSide: const BorderSide(
                                                  color: AppColors.borderLight, width: 1.5)),
                                          focusedBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(12),
                                              borderSide: const BorderSide(
                                                  color: AppColors.primary, width: 2)),
                                          contentPadding: const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 0),
                                          constraints: const BoxConstraints(minHeight: 56),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    _unitToggle(
                                      currentUnit: _weightUnit,
                                      units: const ['kg', 'lbs'],
                                      onPressed: (i) =>
                                          setState(() => _weightUnit = i == 0 ? 'kg' : 'lbs'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          const Divider(
                              color: AppColors.borderLight, height: 1, indent: 20, endIndent: 20),
                          const SizedBox(height: 16),

                          // Chronic conditions
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l10n.t('chronicConditions'),
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textLight1)),
                                const SizedBox(height: 10),
                                Wrap(
                                  children: [
                                    ..._conditions.map(_conditionChip),
                                    GestureDetector(
                                      onTap: _addCondition,
                                      child: Container(
                                        margin: const EdgeInsets.only(right: 8, bottom: 8),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: AppColors.bgLight,
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(
                                              color: AppColors.borderLight,
                                              style: BorderStyle.solid),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.add_rounded,
                                                size: 14, color: AppColors.textLight3),
                                            SizedBox(width: 4),
                                            Text('Add',
                                                style: TextStyle(
                                                    fontSize: 13, color: AppColors.textLight3)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          const Divider(
                              color: AppColors.borderLight, height: 1, indent: 20, endIndent: 20),
                          const SizedBox(height: 16),

                          // Known allergies
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l10n.t('knownAllergies'),
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textLight1)),
                                const SizedBox(height: 10),
                                Wrap(
                                  children: [
                                    ..._allergies.map(_allergyChip),
                                    GestureDetector(
                                      onTap: _addAllergy,
                                      child: Container(
                                        margin: const EdgeInsets.only(right: 8, bottom: 8),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: AppColors.bgLight,
                                          borderRadius: BorderRadius.circular(16),
                                          border:
                                              Border.all(color: AppColors.borderLight),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.add_rounded,
                                                size: 14, color: AppColors.textLight3),
                                            SizedBox(width: 4),
                                            Text('Add',
                                                style: TextStyle(
                                                    fontSize: 13, color: AppColors.textLight3)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // Occupation
                          const Divider(
                              color: AppColors.borderLight, height: 1, indent: 20, endIndent: 20),
                          const SizedBox(height: 16),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l10n.t('occupation'),
                                    style: TextStyle(
                                        fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textLight1)),
                                const SizedBox(height: 8),
                                DropdownButtonFormField<String>(
                                  value: _selectedOccupation,
                                  hint: const Text('Select occupation category'),
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: AppColors.surfaceLight,
                                    border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(color: AppColors.borderLight, width: 1.5)),
                                    enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(color: AppColors.borderLight, width: 1.5)),
                                    focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(color: AppColors.primary, width: 2)),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                                    constraints: const BoxConstraints(minHeight: 56),
                                  ),
                                  items: kOccupationCategories
                                      .map((o) => DropdownMenuItem(value: o, child: Text(o)))
                                      .toList(),
                                  onChanged: (v) => setState(() => _selectedOccupation = v),
                                ),
                              ],
                            ),
                          ),

                          const Divider(
                              color: AppColors.borderLight, height: 1, indent: 20, endIndent: 20),
                          const SizedBox(height: 20),

                          // Consent checkboxes
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                            child: GestureDetector(
                              onTap: () => setState(() => _consent1 = !_consent1),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Checkbox(
                                    value: _consent1,
                                    onChanged: (v) => setState(() => _consent1 = v ?? true),
                                    activeColor: AppColors.primary,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4)),
                                  ),
                                  const SizedBox(width: 4),
                                  const Expanded(
                                    child: Padding(
                                      padding: EdgeInsets.only(top: 12),
                                      child: Text(
                                        'I agree to the Terms of Service and Privacy Policy, including the processing of my personal health information.',
                                        style: TextStyle(
                                            fontSize: 13,
                                            color: AppColors.textLight2,
                                            height: 1.5),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                            child: GestureDetector(
                              onTap: () => setState(() => _consent2 = !_consent2),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Checkbox(
                                    value: _consent2,
                                    onChanged: (v) => setState(() => _consent2 = v ?? true),
                                    activeColor: AppColors.primary,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4)),
                                  ),
                                  const SizedBox(width: 4),
                                  const Expanded(
                                    child: Padding(
                                      padding: EdgeInsets.only(top: 12),
                                      child: Text(
                                        'I confirm the information I provided is accurate to the best of my knowledge.',
                                        style: TextStyle(
                                            fontSize: 13,
                                            color: AppColors.textLight2,
                                            height: 1.5),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: loading
                                ? Container(
                                    height: 56,
                                    decoration: BoxDecoration(
                                      gradient: AppColors.gradientPrimary,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Center(
                                      child: CircularProgressIndicator(
                                          color: Colors.white, strokeWidth: 2.5),
                                    ),
                                  )
                                : GradientButton(
                                    label: l10n.t('completeRegistration'),
                                    onTap: _complete,
                                  ),
                          ),
                          const SizedBox(height: 16),
                          Center(
                            child: GestureDetector(
                              onTap: () {
                                final firstName =
                                    (widget.registrationData['firstName'] as String?) ?? 'there';
                                context.go('/register/complete',
                                    extra: {'firstName': firstName});
                              },
                              child: Text(
                                l10n.t('skipForNow'),
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textLight3),
                              ),
                            ),
                          ),
                          const SizedBox(height: 40),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
