import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/constants/profile_constants.dart';
import '../../../widgets/widgets.dart';

enum _BiologicalSex { male, female, other }

const _kCountries = [
  (code: 'US', name: 'United States', dial: '+1'),
  (code: 'GB', name: 'United Kingdom', dial: '+44'),
  (code: 'EG', name: 'Egypt', dial: '+20'),
  (code: 'SA', name: 'Saudi Arabia', dial: '+966'),
  (code: 'AE', name: 'United Arab Emirates', dial: '+971'),
  (code: 'JO', name: 'Jordan', dial: '+962'),
  (code: 'LB', name: 'Lebanon', dial: '+961'),
  (code: 'KW', name: 'Kuwait', dial: '+965'),
  (code: 'QA', name: 'Qatar', dial: '+974'),
  (code: 'BH', name: 'Bahrain', dial: '+973'),
  (code: 'OM', name: 'Oman', dial: '+968'),
  (code: 'CA', name: 'Canada', dial: '+1'),
  (code: 'AU', name: 'Australia', dial: '+61'),
  (code: 'DE', name: 'Germany', dial: '+49'),
  (code: 'FR', name: 'France', dial: '+33'),
  (code: 'IN', name: 'India', dial: '+91'),
  (code: 'PK', name: 'Pakistan', dial: '+92'),
  (code: 'TR', name: 'Turkey', dial: '+90'),
  (code: 'MA', name: 'Morocco', dial: '+212'),
  (code: 'NG', name: 'Nigeria', dial: '+234'),
];

class RegisterIdentityPage extends StatefulWidget {
  final Map<String, dynamic> registrationData;

  const RegisterIdentityPage({super.key, required this.registrationData});

  @override
  State<RegisterIdentityPage> createState() => _RegisterIdentityPageState();
}

class _RegisterIdentityPageState extends State<RegisterIdentityPage> {
  final _formKey = GlobalKey<FormState>();
  final _dobController = TextEditingController();
  final _phoneController = TextEditingController();
  final _idNumberController = TextEditingController();
  DateTime? _selectedDob;
  _BiologicalSex? _selectedSex;
  String? _sexError;
  String _selectedCountryCode = 'US';
  String _selectedCountryName = 'United States';
  String _selectedIdType = 'National ID';
  String? _selectedGender;
  String? _selectedMaritalStatus;

  // Display label for a lowercase gender/marital value (e.g. 'male' -> 'Male').
  static String _capitalize(String v) =>
      v.isEmpty ? v : '${v[0].toUpperCase()}${v.substring(1)}';

  String get _idLabel {
    switch (_selectedIdType) {
      case 'Passport':
        return 'Passport Number';
      case "Driver's License":
        return 'License Number';
      default:
        return 'ID Number';
    }
  }

  // Backend `register` schema accepts only national_id | ssn | passport. The
  // dropdown shows display labels, so map label -> enum value at submit time.
  // Driver's License has no backend enum → national_id (it is a government-
  // issued national identity document).
  static String _idTypeValue(String label) {
    switch (label) {
      case 'Passport':
        return 'passport';
      case "Driver's License":
      case 'National ID':
      default:
        return 'national_id';
    }
  }

  static const _dropdownDecoration = InputDecoration(
    filled: true,
    fillColor: AppColors.surfaceLight,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(color: AppColors.borderLight, width: 1.5),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(color: AppColors.borderLight, width: 1.5),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(color: AppColors.primary, width: 2),
    ),
    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 0),
    constraints: BoxConstraints(minHeight: 56),
  );

  @override
  void dispose() {
    _dobController.dispose();
    _phoneController.dispose();
    _idNumberController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 25),
      firstDate: DateTime(1920),
      lastDate: DateTime(now.year - 5),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDob = picked;
        _dobController.text =
            '${picked.day.toString().padLeft(2, '0')} / ${picked.month.toString().padLeft(2, '0')} / ${picked.year}';
      });
    }
  }

  void _continue() {
    if (_selectedSex == null) {
      setState(() => _sexError = 'Please select biological sex');
    } else {
      setState(() => _sexError = null);
    }
    if (!_formKey.currentState!.validate() || _selectedSex == null) return;

    final data = Map<String, dynamic>.from(widget.registrationData)
      ..addAll({
        'dateOfBirth': _selectedDob!.toIso8601String().split('T').first,
        'biologicalSex': _selectedSex!.name,
        'phone': _phoneController.text.trim(),
        'nationalId': _idNumberController.text.trim(),
        'country': _selectedCountryName,
        'countryCode': _selectedCountryCode,
        'idType': _idTypeValue(_selectedIdType),
        if (_selectedGender != null) 'gender': _selectedGender,
        if (_selectedMaritalStatus != null) 'maritalStatus': _selectedMaritalStatus,
      });

    context.go('/register/address', extra: data);
  }

  Widget _sexButton(_BiologicalSex sex, String label) {
    final selected = _selectedSex == sex;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _selectedSex = sex;
          _sexError = null;
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 44,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary.withOpacity(0.08) : AppColors.surfaceLight,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.borderLight,
              width: selected ? 2 : 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.primary : AppColors.textLight2,
            ),
          ),
        ),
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
                      onTap: () => context.go('/register'),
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
                      l10n.t('yourIdentity'),
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.t('secureEncrypted'),
                      style: TextStyle(fontSize: 14, color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    Row(children: [
                      Text(l10n.t('step2of4'),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
                      const SizedBox(width: 8),
                      Text('· ${l10n.t('identity')}', style: const TextStyle(fontSize: 13, color: Colors.white70)),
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
                              color: i <= 1 ? Colors.white : Colors.white.withOpacity(0.35),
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
                      const SizedBox(height: 28),

                      // 1. Country dropdown
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.t('country'),
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textLight2)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: _selectedCountryCode,
                              decoration: _dropdownDecoration,
                              style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
                              items: _kCountries
                                  .map((c) => DropdownMenuItem(
                                        value: c.code,
                                        child: Text('${c.dial}  ${c.name}'),
                                      ))
                                  .toList(),
                              onChanged: (v) {
                                if (v == null) return;
                                final country = _kCountries.firstWhere((c) => c.code == v);
                                setState(() {
                                  _selectedCountryCode = country.code;
                                  _selectedCountryName = country.name;
                                });
                              },
                              validator: (v) => v == null ? 'Country is required' : null,
                            ),
                          ],
                        ),
                      ),

                      // 2. Date of Birth
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.t('dateOfBirth'),
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textLight2)),
                            const SizedBox(height: 6),
                            GestureDetector(
                              onTap: _pickDate,
                              child: AbsorbPointer(
                                child: TextFormField(
                                  controller: _dobController,
                                  validator: (v) =>
                                      (v == null || v.isEmpty) ? 'Date of birth is required' : null,
                                  style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
                                  decoration: InputDecoration(
                                    hintText: 'DD / MM / YYYY',
                                    hintStyle:
                                        const TextStyle(fontSize: 16, color: AppColors.textLight3),
                                    suffixIcon: const Icon(Icons.calendar_today_outlined,
                                        color: AppColors.textLight3, size: 18),
                                    filled: true,
                                    fillColor: AppColors.surfaceLight,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide:
                                          const BorderSide(color: AppColors.borderLight, width: 1.5),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide:
                                          const BorderSide(color: AppColors.borderLight, width: 1.5),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide:
                                          const BorderSide(color: AppColors.primary, width: 2),
                                    ),
                                    errorBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide:
                                          const BorderSide(color: AppColors.danger, width: 1.5),
                                    ),
                                    focusedErrorBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide:
                                          const BorderSide(color: AppColors.danger, width: 2),
                                    ),
                                    contentPadding:
                                        const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                                    constraints: const BoxConstraints(minHeight: 56),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 3. Biological Sex
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.t('biologicalSex'),
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textLight2)),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                _sexButton(_BiologicalSex.male, l10n.t('male')),
                                const SizedBox(width: 8),
                                _sexButton(_BiologicalSex.female, l10n.t('female')),
                                const SizedBox(width: 8),
                                _sexButton(_BiologicalSex.other, l10n.t('other')),
                              ],
                            ),
                            if (_sexError != null) ...[
                              const SizedBox(height: 6),
                              Text(_sexError!,
                                  style: const TextStyle(fontSize: 12, color: AppColors.danger)),
                            ],
                          ],
                        ),
                      ),

                      // 3b. Gender
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.t('gender'),
                                style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textLight2)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: _selectedGender,
                              decoration: _dropdownDecoration,
                              isExpanded: true,
                              hint: const Text('Select gender'),
                              style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
                              items: kGenderOptions
                                  .map((g) => DropdownMenuItem(
                                        value: g,
                                        child: Text(g == 'other' ? l10n.t('other') : _capitalize(g)),
                                      ))
                                  .toList(),
                              onChanged: (v) => setState(() => _selectedGender = v),
                            ),
                          ],
                        ),
                      ),

                      // 3c. Marital Status
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.t('maritalStatus'),
                                style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textLight2)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: _selectedMaritalStatus,
                              decoration: _dropdownDecoration,
                              isExpanded: true,
                              hint: const Text('Select marital status'),
                              style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
                              items: kMaritalStatusOptions
                                  .map((m) => DropdownMenuItem(
                                        value: m,
                                        child: Text(_capitalize(m)),
                                      ))
                                  .toList(),
                              onChanged: (v) => setState(() => _selectedMaritalStatus = v),
                            ),
                          ],
                        ),
                      ),

                      // 4. Phone (IntlPhoneField)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: IntlPhoneField(
                          initialCountryCode: _selectedCountryCode,
                          decoration: InputDecoration(
                            labelText: 'Phone Number',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide:
                                    const BorderSide(color: AppColors.borderLight, width: 1.5)),
                            focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.primary, width: 2)),
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                            constraints: const BoxConstraints(minHeight: 56),
                          ),
                          onChanged: (phone) => _phoneController.text = phone.completeNumber,
                          validator: (v) =>
                              (v == null || v.number.isEmpty) ? 'Phone number is required' : null,
                        ),
                      ),

                      // 5. ID Type dropdown
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.t('idType'),
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textLight2)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: _selectedIdType,
                              decoration: _dropdownDecoration,
                              style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
                              items: ['National ID', 'Passport', "Driver's License"]
                                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                                  .toList(),
                              onChanged: (v) => setState(() => _selectedIdType = v!),
                              validator: (v) => v == null ? 'ID type is required' : null,
                            ),
                          ],
                        ),
                      ),

                      // 6. ID Number (FieldBox with encrypted + helperText)
                      FieldBox(
                        label: _idLabel,
                        placeholder: 'Enter your ID number',
                        encrypted: true,
                        helperText:
                            'Stored encrypted with AES-256. Never shared without consent.',
                        controller: _idNumberController,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'ID number is required';
                          if (v.trim().length < 4) return 'Must be at least 4 characters';
                          return null;
                        },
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
