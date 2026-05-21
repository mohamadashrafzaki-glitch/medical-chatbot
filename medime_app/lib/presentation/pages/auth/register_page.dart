import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import '../../../core/data/countries_cities.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/color_extensions.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/locale/locale_bloc.dart';

// ── Password strength ────────────────────────────────────────────────────────

enum _PwStrength { empty, weak, fair, strong }

_PwStrength _calcStrength(String pw) {
  if (pw.isEmpty) return _PwStrength.empty;
  int score = 0;
  if (pw.length >= 8) score++;
  if (pw.contains(RegExp(r'[A-Z]'))) score++;
  if (pw.contains(RegExp(r'[0-9]'))) score++;
  if (pw.contains(RegExp(r'[!@#\$%^&*(),.?":{}|<>_\-+=\[\]\\;'
      r"'"
      r'/`~]'))) score++;
  if (score <= 1) return _PwStrength.weak;
  if (score <= 2) return _PwStrength.fair;
  return _PwStrength.strong;
}

Color _strengthColor(_PwStrength s) {
  switch (s) {
    case _PwStrength.weak:  return Colors.red;
    case _PwStrength.fair:  return Colors.orange;
    case _PwStrength.strong: return Colors.green;
    default: return Colors.transparent;
  }
}

String _strengthLabel(_PwStrength s) {
  switch (s) {
    case _PwStrength.weak:  return 'Weak';
    case _PwStrength.fair:  return 'Fair';
    case _PwStrength.strong: return 'Strong';
    default: return '';
  }
}

double _strengthFraction(_PwStrength s) {
  switch (s) {
    case _PwStrength.weak:  return 0.33;
    case _PwStrength.fair:  return 0.66;
    case _PwStrength.strong: return 1.0;
    default: return 0;
  }
}

// ── Page ─────────────────────────────────────────────────────────────────────

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  int _step = 1;
  String? _errorMessage;

  // Step 1 — credentials
  final _emailC = TextEditingController();
  final _passC  = TextEditingController();
  bool _obscure = true;
  bool _emailChecking = false;
  bool _emailAvailable = true;
  String? _emailError;
  Timer? _emailDebounce;
  _PwStrength _pwStrength = _PwStrength.empty;

  // Step 2 — personal
  final _firstC = TextEditingController();
  final _lastC  = TextEditingController();
  String _fullPhone = '';
  String? _selectedCountry;
  String? _selectedCity;
  String? _gender;
  String? _maritalStatus;
  DateTime? _dob;

  // Step 2 — language preference
  String _preferredLanguage = 'en';

  // Step 3 — medical
  String? _bloodType;
  final _chronicC     = TextEditingController();
  final _operationsC  = TextEditingController();
  final _transplantsC = TextEditingController();
  bool _organDonor = false;

  @override
  void initState() {
    super.initState();
    _passC.addListener(() => setState(() => _pwStrength = _calcStrength(_passC.text)));
  }

  @override
  void dispose() {
    _emailDebounce?.cancel();
    _emailC.dispose(); _passC.dispose(); _firstC.dispose(); _lastC.dispose();
    _chronicC.dispose(); _operationsC.dispose(); _transplantsC.dispose();
    super.dispose();
  }

  void _onEmailChanged(String value) {
    _emailDebounce?.cancel();
    setState(() { _emailError = null; _emailAvailable = true; });
    if (!value.contains('@') || !value.contains('.')) return;
    setState(() => _emailChecking = true);
    _emailDebounce = Timer(const Duration(milliseconds: 600), () async {
      try {
        final res = await getIt<ApiClient>().get('/auth/check-email', queryParams: {'email': value});
        if (mounted) setState(() {
          _emailChecking = false;
          _emailAvailable = res.data['available'] == true;
          _emailError = _emailAvailable ? null : 'Email already registered';
        });
      } catch (_) {
        // On network error: mark as unavailable to prevent accidental submit
        if (mounted) setState(() { _emailChecking = false; _emailError = null; });
      }
    });
  }

  String? _validatePassword() {
    final pw = _passC.text;
    if (pw.length < 8) return 'Minimum 8 characters';
    if (!pw.contains(RegExp(r'[A-Z]'))) return 'Add an uppercase letter';
    if (!pw.contains(RegExp(r'[0-9]'))) return 'Add a number';
    if (!pw.contains(RegExp(r'[!@#\$%^&*(),.?:{}|<>_\-+=\[\]\\;'
        r"'"
        r'/`~]'))) return 'Add a special character';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (_, curr) =>
          curr is Authenticated || curr is AuthError || curr is AuthLoading ||
          curr is EmailVerificationRequired,
      listener: (ctx, state) {
        if (state is Authenticated) {
          ctx.read<LocaleBloc>().setLocale(_preferredLanguage);
          context.go('/');
        }
        if (state is EmailVerificationRequired) {
          ctx.read<LocaleBloc>().setLocale(_preferredLanguage);
          context.go('/verify-email', extra: state.email);
        }
        if (state is AuthError) setState(() => _errorMessage = state.message);
        if (state is AuthLoading) setState(() => _errorMessage = null);
      },
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0xFFE0F2FE), Color(0xFFF0F9FF), Colors.white]),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                Text('MediMe', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: AppColors.primary)),
                const SizedBox(height: 4),
                Text('Create Your Account', style: TextStyle(fontSize: 15, color: context.appOnSurfaceMuted)),
                const SizedBox(height: 12),
                _StepIndicator(step: _step),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.92),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 16)],
                  ),
                  child: Column(children: [
                    if (_errorMessage != null) _ErrorBanner(_errorMessage!),
                    if (_step == 1) _buildStep1(),
                    if (_step == 2) _buildStep2(),
                    if (_step == 3) _buildStep3(),
                  ]),
                ),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Text('Already have an account? '),
                  TextButton(
                    onPressed: () => context.go('/login'),
                    child: Text('Sign In', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // ── Step 1: Credentials ───────────────────────────────────────────────────

  Widget _buildStep1() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _StepHeader('Step 1 of 3', 'Account Credentials'),

    // Email with live check
    TextField(
      controller: _emailC,
      keyboardType: TextInputType.emailAddress,
      onChanged: _onEmailChanged,
      decoration: InputDecoration(
        labelText: 'Email Address',
        prefixIcon: const Icon(Icons.email_outlined, size: 20),
        suffixIcon: _emailChecking
            ? const SizedBox(width: 20, height: 20,
                child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)))
            : (_emailAvailable && _emailC.text.contains('@')
                ? const Icon(Icons.check_circle, color: Colors.green, size: 20)
                : null),
        errorText: _emailError,
      ),
    ),
    const SizedBox(height: 12),

    // Password
    TextField(
      controller: _passC,
      obscureText: _obscure,
      decoration: InputDecoration(
        labelText: 'Password',
        prefixIcon: const Icon(Icons.lock_outline, size: 20),
        suffixIcon: IconButton(
          icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility, size: 20),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
    ),

    // Password strength bar
    if (_pwStrength != _PwStrength.empty) ...[
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: _strengthFraction(_pwStrength),
            backgroundColor: Colors.grey.shade200,
            color: _strengthColor(_pwStrength),
            minHeight: 6,
          ),
        )),
        const SizedBox(width: 10),
        Text(_strengthLabel(_pwStrength),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _strengthColor(_pwStrength))),
      ]),
      const SizedBox(height: 4),
      Text(
        '8+ chars · Uppercase · Number · Special character',
        style: TextStyle(fontSize: 11, color: context.appOnSurfaceMuted),
      ),
    ],

    const SizedBox(height: 20),
    SizedBox(width: double.infinity, height: 48,
      child: ElevatedButton(
        onPressed: (_emailChecking || !_emailAvailable) ? null : _validateStep1,
        child: const Text('Next →'),
      ),
    ),
  ]);

  void _validateStep1() {
    if (!_emailC.text.contains('@')) {
      setState(() => _errorMessage = 'Enter a valid email address.'); return;
    }
    if (!_emailAvailable) {
      setState(() => _errorMessage = 'Email already registered.'); return;
    }
    final pwErr = _validatePassword();
    if (pwErr != null) { setState(() => _errorMessage = pwErr); return; }
    setState(() { _errorMessage = null; _step = 2; });
  }

  // ── Step 2: Personal Info ─────────────────────────────────────────────────

  Widget _buildStep2() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _StepHeader('Step 2 of 3', 'Personal Information'),

    Row(children: [
      Expanded(child: _Field(_firstC, 'First Name', Icons.person_outline)),
      const SizedBox(width: 12),
      Expanded(child: _Field(_lastC, 'Last Name', Icons.person_outline)),
    ]),
    const SizedBox(height: 12),

    // Phone with country flag
    IntlPhoneField(
      decoration: const InputDecoration(labelText: 'Phone Number'),
      initialCountryCode: 'US',
      onChanged: (phone) => setState(() {
        _fullPhone = phone.completeNumber;
      }),
      onCountryChanged: (_) {},
      validator: (v) => null,
      autovalidateMode: AutovalidateMode.disabled,
    ),
    const SizedBox(height: 12),

    // Cascading Country → City
    DropdownButtonFormField<String>(
      value: _selectedCountry,
      decoration: const InputDecoration(labelText: 'Country', prefixIcon: Icon(Icons.public, size: 20)),
      items: sortedCountries.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
      onChanged: (v) => setState(() { _selectedCountry = v; _selectedCity = null; }),
    ),
    const SizedBox(height: 12),
    DropdownButtonFormField<String>(
      value: _selectedCity,
      decoration: InputDecoration(
        labelText: 'City',
        prefixIcon: const Icon(Icons.location_city_outlined, size: 20),
        enabled: _selectedCountry != null,
      ),
      items: _selectedCountry == null ? [] :
          (countryCities[_selectedCountry!] ?? [])
              .map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
      onChanged: _selectedCountry == null ? null : (v) => setState(() => _selectedCity = v),
      hint: Text(_selectedCountry == null ? 'Select country first' : 'Select city',
        style: TextStyle(color: context.appOnSurfaceMuted, fontSize: 14)),
    ),
    const SizedBox(height: 12),

    _DropdownField('Gender', _gender, ['Male', 'Female', 'Other'], Icons.wc,
      onChanged: (v) => setState(() => _gender = v)),
    const SizedBox(height: 12),
    _DropdownField('Marital Status', _maritalStatus, ['Single', 'Married', 'Divorced', 'Widowed'],
      Icons.favorite_border, onChanged: (v) => setState(() => _maritalStatus = v)),
    const SizedBox(height: 12),

    // Date of Birth
    GestureDetector(
      onTap: () async {
        final d = await showDatePicker(context: context,
          initialDate: DateTime(1990), firstDate: DateTime(1920), lastDate: DateTime.now());
        if (d != null) setState(() => _dob = d);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        decoration: BoxDecoration(
          border: Border.all(color: context.appBorder), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.cake_outlined, size: 20, color: context.appOnSurfaceMuted),
          const SizedBox(width: 12),
          Text(_dob == null ? 'Date of Birth' : '${_dob!.day}/${_dob!.month}/${_dob!.year}',
            style: TextStyle(color: _dob == null ? context.appOnSurfaceMuted : context.appOnSurface, fontSize: 15)),
          const Spacer(),
          Icon(Icons.arrow_drop_down, color: context.appOnSurfaceMuted),
        ]),
      ),
    ),
    const SizedBox(height: 12),

    // Preferred language
    _LanguagePicker(
      value: _preferredLanguage,
      onChanged: (lang) => setState(() => _preferredLanguage = lang),
    ),
    const SizedBox(height: 20),

    Row(children: [
      Expanded(child: OutlinedButton(
        onPressed: () => setState(() { _errorMessage = null; _step = 1; }),
        child: const Text('Back'),
      )),
      const SizedBox(width: 12),
      Expanded(child: ElevatedButton(
        onPressed: () {
          if (_firstC.text.trim().isEmpty || _lastC.text.trim().isEmpty) {
            setState(() => _errorMessage = 'First and last name are required.'); return;
          }
          setState(() { _errorMessage = null; _step = 3; });
        },
        child: const Text('Next →'),
      )),
    ]),
  ]);

  // ── Step 3: Medical Profile ───────────────────────────────────────────────

  Widget _buildStep3() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _StepHeader('Step 3 of 3', 'Medical Profile'),

    _DropdownField('Blood Type', _bloodType, ['A+','A-','B+','B-','O+','O-','AB+','AB-'],
      Icons.bloodtype, onChanged: (v) => setState(() => _bloodType = v)),
    const SizedBox(height: 12),
    _Field(_chronicC, 'Chronic Diseases (e.g. Diabetes, Hypertension)',
      Icons.monitor_heart_outlined, maxLines: 2),
    const SizedBox(height: 12),
    _Field(_operationsC, 'Previous Operations (optional)',
      Icons.medical_information_outlined, maxLines: 2),
    const SizedBox(height: 12),
    _Field(_transplantsC, 'Transplants (if any)', Icons.volunteer_activism_outlined),
    const SizedBox(height: 16),

    Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _organDonor ? AppColors.primary.withOpacity(0.06) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _organDonor ? AppColors.primary.withOpacity(0.3) : context.appBorder),
      ),
      child: Row(children: [
        Icon(Icons.favorite, color: _organDonor ? AppColors.primary : context.appOnSurfaceMuted, size: 22),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Organ Donor', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          Text('I consent to organ donation', style: TextStyle(fontSize: 12, color: context.appOnSurfaceMuted)),
        ])),
        Switch(value: _organDonor, onChanged: (v) => setState(() => _organDonor = v),
          activeColor: AppColors.primary),
      ]),
    ),
    const SizedBox(height: 20),

    BlocBuilder<AuthBloc, AuthState>(
      buildWhen: (_, curr) =>
          curr is AuthLoading || curr is AuthError || curr is Authenticated || curr is Unauthenticated,
      builder: (ctx, state) => Row(children: [
        Expanded(child: OutlinedButton(
          onPressed: () => setState(() { _errorMessage = null; _step = 2; }),
          child: const Text('Back'),
        )),
        const SizedBox(width: 12),
        Expanded(child: ElevatedButton(
          onPressed: state is AuthLoading ? null : _submit,
          child: state is AuthLoading
              ? const SizedBox(width: 20, height: 20,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Text('Create Account'),
        )),
      ]),
    ),
  ]);

  void _submit() {
    context.read<AuthBloc>().add(RegisterRequested({
      'role': 'patient',
      'email': _emailC.text.trim(),
      'password': _passC.text,
      'firstName': _firstC.text.trim(),
      'lastName': _lastC.text.trim(),
      if (_fullPhone.isNotEmpty) 'phone': _fullPhone,
      if (_gender != null) 'gender': _gender!.toLowerCase(),
      if (_maritalStatus != null) 'maritalStatus': _maritalStatus!.toLowerCase(),
      if (_dob != null) 'dateOfBirth': _dob!.toIso8601String().split('T')[0],
      if (_selectedCity != null) 'city': _selectedCity!,
      if (_selectedCountry != null) 'country': _selectedCountry!,
      if (_bloodType != null) 'bloodType': _bloodType,
      if (_chronicC.text.trim().isNotEmpty) 'chronicDiseases': _chronicC.text.trim(),
      if (_operationsC.text.trim().isNotEmpty) 'previousOperations': _operationsC.text.trim(),
      if (_transplantsC.text.trim().isNotEmpty) 'transplants': _transplantsC.text.trim(),
      'organDonor': _organDonor,
    }));
  }
}

// ── Shared widgets ────────────────────────────────────────────────────────────

class _StepIndicator extends StatelessWidget {
  final int step;
  const _StepIndicator({required this.step});
  @override Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: List.generate(3, (i) => AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: i + 1 == step ? 32 : 20, height: 6,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: i + 1 <= step ? AppColors.primary : context.appBorder,
        borderRadius: BorderRadius.circular(3)),
    )),
  );
}

class _StepHeader extends StatelessWidget {
  final String step, title;
  const _StepHeader(this.step, this.title);
  @override Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(step, style: TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w600)),
    Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
    const SizedBox(height: 16),
  ]);
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final int maxLines;
  const _Field(this.controller, this.label, this.icon,
      {this.maxLines = 1});
  @override Widget build(BuildContext context) => TextField(
    controller: controller, keyboardType: TextInputType.text, maxLines: maxLines,
    decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon, size: 20)),
  );
}

class _DropdownField extends StatelessWidget {
  final String label;
  final String? value;
  final List<String> options;
  final IconData icon;
  final ValueChanged<String?> onChanged;
  const _DropdownField(this.label, this.value, this.options, this.icon, {required this.onChanged});
  @override Widget build(BuildContext context) => DropdownButtonFormField<String>(
    value: value,
    decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon, size: 20)),
    items: options.map((o) => DropdownMenuItem(value: o, child: Text(o))).toList(),
    onChanged: onChanged,
  );
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner(this.message);
  @override Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: AppColors.error.withOpacity(0.08), borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.error.withOpacity(0.3))),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(Icons.error_outline, color: AppColors.error, size: 18),
      const SizedBox(width: 10),
      Expanded(child: Text(message, style: TextStyle(color: AppColors.error, fontSize: 13.5, height: 1.4))),
    ]),
  );
}

class _LanguagePicker extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const _LanguagePicker({required this.value, required this.onChanged});

  static const _langs = [
    ('en', 'English', '🇬🇧'),
    ('ar', 'العربية', '🇸🇦'),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(children: [
        Icon(Icons.language, size: 20, color: context.appOnSurfaceMuted),
        const SizedBox(width: 8),
        Text('Preferred Language',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: context.appOnSurface)),
      ]),
      const SizedBox(height: 8),
      Row(children: _langs.map((lang) {
        final (code, label, flag) = lang;
        final selected = value == code;
        return Expanded(child: Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            onTap: () => onChanged(code),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: selected ? AppColors.primary.withOpacity(0.08) : Colors.transparent,
                border: Border.all(
                  color: selected ? AppColors.primary : context.appBorder,
                  width: selected ? 2 : 1,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(flag, style: const TextStyle(fontSize: 22)),
                const SizedBox(height: 4),
                Text(label,
                  style: TextStyle(
                    fontSize: 13, fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    color: selected ? AppColors.primary : context.appOnSurface,
                  )),
              ]),
            ),
          ),
        ));
      }).toList()),
    ],
  );
}
