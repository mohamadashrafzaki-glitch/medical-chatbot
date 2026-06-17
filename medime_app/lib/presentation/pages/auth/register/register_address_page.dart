import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../widgets/widgets.dart';
import '../../../../core/constants/profile_constants.dart';
import '../../../../core/data/countries_cities.dart';

class RegisterAddressPage extends StatefulWidget {
  final Map<String, dynamic> registrationData;

  const RegisterAddressPage({super.key, required this.registrationData});

  @override
  State<RegisterAddressPage> createState() => _RegisterAddressPageState();
}

class _RegisterAddressPageState extends State<RegisterAddressPage> {
  final _formKey = GlobalKey<FormState>();
  final _streetController = TextEditingController();
  String? _selectedCountry;
  String? _selectedCity;
  String? _selectedRelationship;
  final _emergencyNameController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();
  bool _showEmergency = false;

  @override
  void dispose() {
    _streetController.dispose();
    _emergencyNameController.dispose();
    _emergencyPhoneController.dispose();
    super.dispose();
  }

  String? _validateRequired(String? v, String field) {
    if (v == null || v.trim().isEmpty) return '$field is required';
    return null;
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) return;

    // Backend reads city/country as TOP-LEVEL keys (not nested under address).
    // Keep the street string flat too so it is still captured.
    final data = Map<String, dynamic>.from(widget.registrationData)
      ..addAll({
        'street': _streetController.text.trim(),
        if (_selectedCity != null) 'city': _selectedCity,
        if (_selectedCountry != null) 'country': _selectedCountry,
        if (_showEmergency) ...{
          if (_emergencyNameController.text.trim().isNotEmpty)
            'emergencyContactName': _emergencyNameController.text.trim(),
          if (_selectedRelationship != null && _selectedRelationship!.isNotEmpty)
            'emergencyContactRelationship': _selectedRelationship,
          if (_emergencyPhoneController.text.trim().isNotEmpty)
            'emergencyContactPhone': _emergencyPhoneController.text.trim(),
        },
      });

    context.go('/register/clinical', extra: data);
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.textLight3,
            letterSpacing: 0.5,
          ),
        ),
      );

  InputDecoration _inputDec(String hint, {Widget? prefix}) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 16, color: AppColors.textLight3),
        prefixIcon: prefix,
        filled: true,
        fillColor: AppColors.surfaceLight,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderLight, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderLight, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
        constraints: const BoxConstraints(minHeight: 56),
      );

  Widget _rawField({
    required String label,
    required String placeholder,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    Widget? prefix,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2)),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            validator: validator,
            style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
            decoration: _inputDec(placeholder, prefix: prefix),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final topPad = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Gradient header ───────────────────────────────────────────
              Container(
                decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
                padding: EdgeInsets.fromLTRB(20, topPad + 16, 20, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: () =>
                          context.go('/register/identity', extra: widget.registrationData),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.t('locationEmergency'),
                      style: const TextStyle(
                          fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.t('careCoordination'),
                      style: TextStyle(fontSize: 14, color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    Row(children: [
                      Text(l10n.t('step3of4'),
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
                      const SizedBox(width: 8),
                      Text('· ${l10n.t('location')}', style: const TextStyle(fontSize: 13, color: Colors.white70)),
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
                              color: i <= 2 ? Colors.white : Colors.white.withOpacity(0.35),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // ── White card ────────────────────────────────────────────────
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
                      _sectionLabel(l10n.t('yourAddress')),
                      _rawField(
                        label: l10n.t('streetAddress'),
                        placeholder: '123 Main Street, Apt 4B',
                        controller: _streetController,
                        validator: (v) => _validateRequired(v, 'Street address'),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.t('country'),
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: _selectedCountry,
                              hint: const Text('Select country'),
                              isExpanded: true,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: AppColors.surfaceLight,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: AppColors.borderLight, width: 1.5),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: AppColors.borderLight, width: 1.5),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: AppColors.primary, width: 2),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                                constraints: const BoxConstraints(minHeight: 56),
                              ),
                              items: sortedCountries
                                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                                  .toList(),
                              onChanged: (v) => setState(() {
                                _selectedCountry = v;
                                _selectedCity = null;
                              }),
                            ),
                            const SizedBox(height: 14),
                            Text(l10n.t('city'),
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: _selectedCity,
                              hint: Text(_selectedCountry == null ? 'Select country first' : 'Select city'),
                              isExpanded: true,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: AppColors.surfaceLight,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: AppColors.borderLight, width: 1.5),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: AppColors.borderLight, width: 1.5),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: AppColors.primary, width: 2),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                                constraints: const BoxConstraints(minHeight: 56),
                              ),
                              items: (_selectedCountry != null ? (countryCities[_selectedCountry] ?? []) : <String>[])
                                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                                  .toList(),
                              onChanged: _selectedCountry == null ? null : (v) => setState(() => _selectedCity = v),
                            ),
                          ],
                        ),
                      ),

                      // Emergency contact — collapsible
                      const Divider(color: AppColors.borderLight, height: 1),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: OutlinedButton.icon(
                          onPressed: () => setState(() => _showEmergency = !_showEmergency),
                          icon: Icon(_showEmergency ? Icons.remove : Icons.add, size: 16),
                          label: Text(_showEmergency
                              ? l10n.t('removeEmergencyContact')
                              : l10n.t('addEmergencyContact')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      if (_showEmergency) ...[
                        const SizedBox(height: 14),
                        _rawField(
                          label: l10n.t('contactName'),
                          placeholder: 'Jane Doe',
                          controller: _emergencyNameController,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l10n.t('relationship'),
                                  style: const TextStyle(
                                      fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2)),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String>(
                                value: _selectedRelationship,
                                hint: const Text('Select relationship'),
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
                                items: kRelationshipTypes
                                    .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                                    .toList(),
                                onChanged: (v) => setState(() => _selectedRelationship = v),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l10n.t('phone'),
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textLight2)),
                              const SizedBox(height: 6),
                              IntlPhoneField(
                                key: const ValueKey('emergencyPhoneField'),
                                initialCountryCode: 'US',
                                decoration: InputDecoration(
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: const BorderSide(
                                          color: AppColors.borderLight, width: 1.5)),
                                  focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: const BorderSide(
                                          color: AppColors.primary, width: 2)),
                                  contentPadding:
                                      const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                                  constraints: const BoxConstraints(minHeight: 56),
                                ),
                                onChanged: (phone) =>
                                    _emergencyPhoneController.text = phone.completeNumber,
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),

                      // Skip button
                      Center(
                        child: TextButton(
                          onPressed: () => context.go('/register/clinical',
                              extra: widget.registrationData),
                          child: Text(
                            l10n.t('skipStep'),
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textLight3),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),

                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: GradientButton(
                          label: l10n.t('continueBtn'),
                          onTap: _continue,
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
      ),
    );
  }
}
