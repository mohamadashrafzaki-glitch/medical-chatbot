import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../blocs/auth/auth_bloc.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  int _step = 1;
  String? _errorMessage;

  // Step 1
  final _emailC = TextEditingController();
  final _passC  = TextEditingController();
  bool _obscure = true;

  // Step 2
  final _firstC   = TextEditingController();
  final _lastC    = TextEditingController();
  final _phoneC   = TextEditingController();
  final _cityC    = TextEditingController();
  final _countryC = TextEditingController();
  String? _gender;
  String? _maritalStatus;
  DateTime? _dob;

  // Step 3
  String? _bloodType;
  final _chronicC    = TextEditingController();
  final _operationsC = TextEditingController();
  final _transplantsC= TextEditingController();
  bool _organDonor   = false;

  @override
  void dispose() {
    _emailC.dispose(); _passC.dispose(); _firstC.dispose(); _lastC.dispose();
    _phoneC.dispose(); _cityC.dispose(); _countryC.dispose();
    _chronicC.dispose(); _operationsC.dispose(); _transplantsC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (prev, curr) =>
          curr is Authenticated || curr is AuthError || curr is AuthLoading,
      listener: (ctx, state) {
        if (state is Authenticated) context.go('/');
        if (state is AuthError) setState(() => _errorMessage = state.message);
        if (state is AuthLoading) setState(() => _errorMessage = null);
      },
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0xFFE0F2FE), Color(0xFFF0F9FF), Colors.white]),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                Text('MediMe', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: AppColors.primary)),
                const SizedBox(height: 4),
                Text('Create Your Account', style: TextStyle(fontSize: 15, color: AppColors.textSecondary)),
                const SizedBox(height: 12),
                // Step indicator
                Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(3, (i) =>
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: i + 1 == _step ? 32 : 20, height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i + 1 <= _step ? AppColors.primary : AppColors.divider,
                      borderRadius: BorderRadius.circular(3)),
                  ),
                )),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.92),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 16)]),
                  child: Column(children: [
                    if (_errorMessage != null) _ErrorBanner(_errorMessage!),
                    if (_step == 1) _stepCredentials(),
                    if (_step == 2) _stepPersonal(),
                    if (_step == 3) _stepMedical(),
                  ]),
                ),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Flexible(child: Text('Already have an account? ')),
                  TextButton(onPressed: () => context.go('/login'),
                    child: Text('Sign In', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600))),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // ── Step 1: Credentials ────────────────────────────────────────────────────
  Widget _stepCredentials() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _StepHeader('Step 1 of 3', 'Account Credentials'),
    _Field(_emailC, 'Email Address', Icons.email_outlined, type: TextInputType.emailAddress),
    const SizedBox(height: 12),
    TextField(
      controller: _passC,
      obscureText: _obscure,
      keyboardType: TextInputType.visiblePassword,
      decoration: InputDecoration(
        labelText: 'Password (min 8 characters)',
        prefixIcon: const Icon(Icons.lock_outline, size: 20),
        suffixIcon: IconButton(
          icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility, size: 20),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
    ),
    const SizedBox(height: 20),
    _NextButton(onPressed: () {
      if (!_emailC.text.contains('@')) { setState(() => _errorMessage = 'Please enter a valid email address.'); return; }
      if (_passC.text.length < 8) { setState(() => _errorMessage = 'Password must be at least 8 characters.'); return; }
      setState(() { _errorMessage = null; _step = 2; });
    }),
  ]);

  // ── Step 2: Personal Info ─────────────────────────────────────────────────
  Widget _stepPersonal() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _StepHeader('Step 2 of 3', 'Personal Information'),
    Row(children: [
      Expanded(child: _Field(_firstC, 'First Name', Icons.person_outline)),
      const SizedBox(width: 12),
      Expanded(child: _Field(_lastC, 'Last Name', Icons.person_outline)),
    ]),
    const SizedBox(height: 12),
    _Field(_phoneC, 'Phone Number', Icons.phone_outlined, type: TextInputType.phone),
    const SizedBox(height: 12),
    _Dropdown('Gender', _gender, ['Male', 'Female', 'Other'], Icons.wc,
      onChanged: (v) => setState(() => _gender = v)),
    const SizedBox(height: 12),
    _Dropdown('Marital Status', _maritalStatus, ['Single', 'Married', 'Divorced', 'Widowed'], Icons.favorite_border,
      onChanged: (v) => setState(() => _maritalStatus = v)),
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
          border: Border.all(color: AppColors.divider),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Icon(Icons.cake_outlined, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Text(_dob == null ? 'Date of Birth' : '${_dob!.day}/${_dob!.month}/${_dob!.year}',
            style: TextStyle(color: _dob == null ? AppColors.textSecondary : AppColors.textPrimary, fontSize: 15)),
          const Spacer(),
          Icon(Icons.arrow_drop_down, color: AppColors.textSecondary),
        ]),
      ),
    ),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: _Field(_cityC, 'City', Icons.location_city_outlined)),
      const SizedBox(width: 12),
      Expanded(child: _Field(_countryC, 'Country', Icons.public)),
    ]),
    const SizedBox(height: 20),
    _NavButtons(onBack: () => setState(() { _errorMessage = null; _step = 1; }), onNext: () {
      if (_firstC.text.trim().isEmpty || _lastC.text.trim().isEmpty) {
        setState(() => _errorMessage = 'First and last name are required.'); return;
      }
      setState(() { _errorMessage = null; _step = 3; });
    }),
  ]);

  // ── Step 3: Medical Profile ───────────────────────────────────────────────
  Widget _stepMedical() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _StepHeader('Step 3 of 3', 'Medical Profile'),
    _Dropdown('Blood Type', _bloodType, ['A+','A-','B+','B-','O+','O-','AB+','AB-'], Icons.bloodtype,
      onChanged: (v) => setState(() => _bloodType = v)),
    const SizedBox(height: 12),
    _Field(_chronicC, 'Chronic Diseases (e.g. Diabetes, Hypertension)', Icons.monitor_heart_outlined, maxLines: 2),
    const SizedBox(height: 12),
    _Field(_operationsC, 'Previous Operations (optional)', Icons.medical_information_outlined, maxLines: 2),
    const SizedBox(height: 12),
    _Field(_transplantsC, 'Transplants (if any)', Icons.volunteer_activism_outlined),
    const SizedBox(height: 16),
    // Organ Donor toggle
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _organDonor ? AppColors.primary.withOpacity(0.06) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _organDonor ? AppColors.primary.withOpacity(0.3) : AppColors.divider),
      ),
      child: Row(children: [
        Icon(Icons.favorite, color: _organDonor ? AppColors.primary : AppColors.textSecondary, size: 22),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Organ Donor', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          Text('I consent to organ donation', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ])),
        Switch(value: _organDonor, onChanged: (v) => setState(() => _organDonor = v),
          activeColor: AppColors.primary),
      ]),
    ),
    const SizedBox(height: 20),
    BlocBuilder<AuthBloc, AuthState>(
      buildWhen: (prev, curr) =>
          curr is AuthLoading || curr is AuthError || curr is Authenticated || curr is Unauthenticated,
      builder: (ctx, state) =>
      Row(children: [
        Expanded(child: OutlinedButton(
          onPressed: () => setState(() { _errorMessage = null; _step = 2; }),
          child: const Text('Back'),
        )),
        const SizedBox(width: 12),
        Expanded(child: ElevatedButton(
          onPressed: state is AuthLoading ? null : _submit,
          child: state is AuthLoading
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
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
      'phone': _phoneC.text.trim(),
      if (_gender != null) 'gender': _gender!.toLowerCase(),
      if (_maritalStatus != null) 'maritalStatus': _maritalStatus!.toLowerCase(),
      if (_dob != null) 'dateOfBirth': _dob!.toIso8601String().split('T')[0],
      if (_cityC.text.trim().isNotEmpty) 'city': _cityC.text.trim(),
      if (_countryC.text.trim().isNotEmpty) 'country': _countryC.text.trim(),
      if (_bloodType != null) 'bloodType': _bloodType,
      if (_chronicC.text.trim().isNotEmpty) 'chronicDiseases': _chronicC.text.trim(),
      if (_operationsC.text.trim().isNotEmpty) 'previousOperations': _operationsC.text.trim(),
      if (_transplantsC.text.trim().isNotEmpty) 'transplants': _transplantsC.text.trim(),
      'organDonor': _organDonor,
    }));
  }
}

// ── Shared helpers ─────────────────────────────────────────────────────────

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
  final TextInputType type;
  final int maxLines;
  const _Field(this.controller, this.label, this.icon,
      {this.type = TextInputType.text, this.maxLines = 1});
  @override Widget build(BuildContext context) => TextField(
    controller: controller, keyboardType: type, maxLines: maxLines,
    decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon, size: 20)),
  );
}

class _Dropdown extends StatelessWidget {
  final String label;
  final String? value;
  final List<String> options;
  final IconData icon;
  final ValueChanged<String?> onChanged;
  const _Dropdown(this.label, this.value, this.options, this.icon, {required this.onChanged});
  @override Widget build(BuildContext context) => DropdownButtonFormField<String>(
    value: value,
    decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon, size: 20)),
    items: options.map((o) => DropdownMenuItem(value: o, child: Text(o))).toList(),
    onChanged: onChanged,
  );
}

class _NextButton extends StatelessWidget {
  final VoidCallback onPressed;
  const _NextButton({required this.onPressed});
  @override Widget build(BuildContext context) => SizedBox(width: double.infinity, height: 48,
    child: ElevatedButton(onPressed: onPressed, child: const Text('Next →')));
}

class _NavButtons extends StatelessWidget {
  final VoidCallback onBack, onNext;
  const _NavButtons({required this.onBack, required this.onNext});
  @override Widget build(BuildContext context) => Row(children: [
    Expanded(child: OutlinedButton(onPressed: onBack, child: const Text('Back'))),
    const SizedBox(width: 12),
    Expanded(child: ElevatedButton(onPressed: onNext, child: const Text('Next →'))),
  ]);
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
