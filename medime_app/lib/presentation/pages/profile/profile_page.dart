import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/color_extensions.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/utils/error_handler.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/auth/auth_bloc.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _repo = getIt<UserRepository>();
  Map<String, dynamic> _p = {};
  bool _loading = true;
  bool _editing = false;
  bool _saving  = false;

  // Editable controllers
  late final TextEditingController _firstC, _lastC, _phoneC, _cityC, _countryC,
      _chronicC, _operationsC, _transplantsC, _currentPwC, _newPwC, _confirmPwC,
      _emailC;
  String? _gender, _blood, _marital;
  bool _organDonor = false;
  DateTime? _dob;

  @override
  void initState() {
    super.initState();
    _firstC = TextEditingController(); _lastC = TextEditingController();
    _phoneC = TextEditingController(); _cityC = TextEditingController();
    _countryC = TextEditingController(); _chronicC = TextEditingController();
    _operationsC = TextEditingController(); _transplantsC = TextEditingController();
    _currentPwC = TextEditingController(); _newPwC = TextEditingController();
    _confirmPwC = TextEditingController(); _emailC = TextEditingController();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_firstC,_lastC,_phoneC,_cityC,_countryC,
        _chronicC,_operationsC,_transplantsC,_currentPwC,_newPwC,_confirmPwC,_emailC]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _p = (await _repo.getProfile()).toJson();
      _populateControllers();
    } catch (_) {}
    setState(() => _loading = false);
  }

  void _populateControllers() {
    _firstC.text   = _p['first_name'] ?? '';
    _lastC.text    = _p['last_name']  ?? '';
    _emailC.text   = _p['email']      ?? '';
    _phoneC.text   = _p['phone']      ?? '';
    _cityC.text    = _p['city']       ?? '';
    _countryC.text = _p['country']    ?? '';
    _chronicC.text    = _p['chronic_diseases']    ?? '';
    _operationsC.text = _p['previous_operations'] ?? '';
    _transplantsC.text= _p['transplants']         ?? '';
    _organDonor = _p['organ_donor'] == true;
    final g = (_p['gender'] ?? '').toString().toLowerCase();
    _gender  = g == 'male' ? 'Male' : g == 'female' ? 'Female' : g == 'other' ? 'Other' : null;
    final b = _p['blood_type'] ?? '';
    _blood   = ['A+','A-','B+','B-','O+','O-','AB+','AB-'].contains(b) ? b : null;
    final m = (_p['marital_status'] ?? '').toString().toLowerCase();
    _marital = m.isEmpty ? null : '${m[0].toUpperCase()}${m.substring(1)}';
    if (_p['date_of_birth'] != null) {
      try { _dob = DateTime.parse(_p['date_of_birth']); } catch (_) {}
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      // Handle email change separately (requires OTP)
      final newEmail = _emailC.text.trim();
      final currentEmail = _p['email'] ?? '';
      if (newEmail.isNotEmpty && newEmail != currentEmail) {
        await _repo.requestEmailChange(newEmail);
        setState(() => _saving = false);
        if (mounted) await _showEmailOtpDialog(newEmail);
        return;
      }

      await _repo.updateProfile({
        'firstName': _firstC.text.trim(),
        'lastName':  _lastC.text.trim(),
        'phone':     _phoneC.text.trim(),
        'city':      _cityC.text.trim(),
        'country':   _countryC.text.trim(),
        if (_gender != null) 'gender': _gender!.toLowerCase(),
        if (_marital != null) 'maritalStatus': _marital!.toLowerCase(),
        if (_dob != null) 'dateOfBirth': _dob!.toIso8601String().split('T')[0],
        if (_blood != null) 'bloodType': _blood,
        'chronicDiseases':    _chronicC.text.trim(),
        'previousOperations': _operationsC.text.trim(),
        'transplants':        _transplantsC.text.trim(),
        'organDonor':         _organDonor,
      });
      await _load();
      setState(() => _editing = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile saved!'), backgroundColor: Colors.green));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(e)), backgroundColor: AppColors.error));
    }
    setState(() => _saving = false);
  }

  Future<void> _showEmailOtpDialog(String newEmail) async {
    final otpC = TextEditingController();
    String? dialogError;
    bool verifying = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Verify New Email'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('A 6-digit code was sent to $newEmail',
              style: TextStyle(color: context.appOnSurfaceMuted, fontSize: 13)),
            const SizedBox(height: 16),
            TextField(
              controller: otpC,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: InputDecoration(labelText: 'Verification Code', errorText: dialogError),
            ),
          ]),
          actions: [
            TextButton(
              onPressed: () { otpC.dispose(); Navigator.pop(ctx); },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: verifying ? null : () async {
                setS(() { verifying = true; dialogError = null; });
                try {
                  await _repo.verifyEmailChange(otpC.text.trim());
                  otpC.dispose();
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _load();
                  setState(() => _editing = false);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Email updated!'), backgroundColor: Colors.green));
                } catch (e) {
                  setS(() { verifying = false; dialogError = friendlyError(e); });
                }
              },
              child: verifying
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changePassword() async {
    if (_newPwC.text != _confirmPwC.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('New passwords do not match'), backgroundColor: Colors.red));
      return;
    }
    if (_newPwC.text.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password must be at least 8 characters'), backgroundColor: Colors.red));
      return;
    }
    try {
      await _repo.changePassword(_currentPwC.text, _newPwC.text);
      _currentPwC.clear(); _newPwC.clear(); _confirmPwC.clear();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated!'), backgroundColor: Colors.green));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(e)), backgroundColor: AppColors.error));
    }
  }

  int _age() {
    if (_dob == null) return 0;
    final today = DateTime.now();
    int age = today.year - _dob!.year;
    if (today.month < _dob!.month || (today.month == _dob!.month && today.day < _dob!.day)) age--;
    return age;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final name = '${_p['first_name'] ?? ''} ${_p['last_name'] ?? ''}'.trim();
    final initials = [_p['first_name'], _p['last_name']]
        .where((s) => s != null && s.isNotEmpty).map((s) => s![0]).join().toUpperCase();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (!_editing)
            TextButton.icon(
              onPressed: () => setState(() => _editing = true),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit'),
            )
          else ...[
            TextButton(onPressed: () { _populateControllers(); setState(() => _editing = false); },
              child: const Text('Cancel')),
            _saving
              ? const Padding(padding: EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
              : TextButton(onPressed: _save,
                  child: Text('Save', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700))),
          ],
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(children: [

          // ── Avatar + name ────────────────────────────────────────────────
          Container(
            width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 28),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [AppColors.primary, AppColors.primary.withOpacity(0.7)]),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(children: [
              CircleAvatar(radius: 44, backgroundColor: Colors.white.withOpacity(0.3),
                child: Text(initials.isEmpty ? 'U' : initials,
                  style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800))),
              const SizedBox(height: 12),
              Text(name.isEmpty ? 'New User' : name,
                style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(_p['email'] ?? '', style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 14)),
              if (_dob != null && _age() > 0) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                  child: Text('${_age()} years old', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 20),

          // ── Personal Information ─────────────────────────────────────────
          _SectionCard(
            title: 'Personal Information',
            icon: Icons.person_outline,
            iconColor: AppColors.primary,
            children: _editing ? [
              _EditRow('First Name', _firstC, Icons.badge_outlined),
              _EditRow('Last Name',  _lastC,  Icons.badge_outlined),
              _EditRow('Email',      _emailC, Icons.email_outlined, type: TextInputType.emailAddress),
              _EditRow('Phone',      _phoneC, Icons.phone_outlined, type: TextInputType.phone),
              _DropdownRow('Gender', _gender, ['Male','Female','Other'], Icons.wc,
                onChanged: (v) => setState(() => _gender = v)),
              _DropdownRow('Marital Status', _marital, ['Single','Married','Divorced','Widowed'],
                Icons.favorite_border, onChanged: (v) => setState(() => _marital = v)),
              _DateRow('Date of Birth', _dob, Icons.cake_outlined,
                onPick: (d) => setState(() => _dob = d)),
              _EditRow('City',    _cityC,    Icons.location_city_outlined),
              _EditRow('Country', _countryC, Icons.public),
            ] : [
              _InfoRow('Full Name',      name.isEmpty ? '—' : name),
              _InfoRow('Email',          _p['email']   ?? '—'),
              _InfoRow('Phone',          _p['phone']   ?? '—'),
              _InfoRow('Gender',         _cap(_p['gender'])),
              _InfoRow('Marital Status', _cap(_p['marital_status'])),
              _InfoRow('Date of Birth',  _formatDob(_p['date_of_birth'])),
              _InfoRow('Age',            _dob != null && _age() > 0 ? '${_age()} years' : '—'),
              _InfoRow('Location',       [_p['city'], _p['country']].where((v) => v != null && v.isNotEmpty).join(', ').ifEmpty('—')),
            ],
          ),
          const SizedBox(height: 16),

          // ── Medical Information ──────────────────────────────────────────
          _SectionCard(
            title: 'Medical Information',
            icon: Icons.medical_information_outlined,
            iconColor: const Color(0xFF10B981),
            children: _editing ? [
              _DropdownRow('Blood Type', _blood, ['A+','A-','B+','B-','O+','O-','AB+','AB-'],
                Icons.bloodtype, onChanged: (v) => setState(() => _blood = v)),
              _EditRow('Chronic Diseases', _chronicC, Icons.monitor_heart_outlined, maxLines: 2),
              _EditRow('Previous Operations (optional)', _operationsC, Icons.medical_services_outlined, maxLines: 2),
              _EditRow('Transplants', _transplantsC, Icons.volunteer_activism_outlined),
              _ToggleRow('Organ Donor', _organDonor, Icons.favorite,
                onChanged: (v) => setState(() => _organDonor = v)),
            ] : [
              _InfoRow('Blood Type',          _p['blood_type']          ?? '—'),
              _InfoRow('Chronic Diseases',    _p['chronic_diseases']    ?? '—'),
              _InfoRow('Previous Operations', _p['previous_operations'] ?? '—'),
              _InfoRow('Transplants',         _p['transplants']         ?? '—'),
              _OrganDonorRow(_p['organ_donor'] == true),
            ],
          ),
          const SizedBox(height: 16),

          // ── Change Password ──────────────────────────────────────────────
          _SectionCard(
            title: 'Change Password',
            icon: Icons.lock_outline,
            iconColor: const Color(0xFF8B5CF6),
            children: [
              _PwField(_currentPwC, 'Current Password'),
              const SizedBox(height: 10),
              _PwField(_newPwC, 'New Password'),
              const SizedBox(height: 10),
              _PwField(_confirmPwC, 'Confirm New Password'),
              const SizedBox(height: 14),
              SizedBox(width: double.infinity, child: ElevatedButton(
                onPressed: _changePassword,
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF8B5CF6), foregroundColor: Colors.white),
                child: const Text('Update Password'),
              )),
            ],
          ),
          const SizedBox(height: 24),

          // ── Sign Out ────────────────────────────────────────────────────
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: () {
              context.read<AuthBloc>().add(LogoutRequested());
              context.go('/login');
            },
            icon: const Icon(Icons.logout, color: AppColors.error),
            label: const Text('Sign Out', style: TextStyle(color: AppColors.error)),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: AppColors.error.withOpacity(0.3)),
              padding: const EdgeInsets.symmetric(vertical: 14)),
          )),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }

  String _cap(dynamic v) {
    if (v == null || v.toString().isEmpty) return '—';
    final s = v.toString();
    return '${s[0].toUpperCase()}${s.substring(1)}';
  }

  String _formatDob(dynamic v) {
    if (v == null) return '—';
    try {
      final d = DateTime.parse(v.toString());
      return '${d.day}/${d.month}/${d.year}';
    } catch (_) { return v.toString(); }
  }
}

// ── Section card ─────────────────────────────────────────────────────────────
class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final List<Widget> children;
  const _SectionCard({required this.title, required this.icon, required this.iconColor, required this.children});

  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 2))]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: iconColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: iconColor, size: 20)),
        const SizedBox(width: 10),
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 16),
      ...children,
    ]),
  );
}

// ── Read-only row ─────────────────────────────────────────────────────────────
class _InfoRow extends StatelessWidget {
  final String label, value;
  const _InfoRow(this.label, this.value);
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 145, child: Text(label, style: TextStyle(color: context.appOnSurfaceMuted, fontSize: 14))),
      Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14))),
    ]),
  );
}

class _OrganDonorRow extends StatelessWidget {
  final bool value;
  const _OrganDonorRow(this.value);
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(children: [
      SizedBox(width: 145, child: Text('Organ Donor', style: TextStyle(color: context.appOnSurfaceMuted, fontSize: 14))),
      Icon(Icons.favorite, size: 16, color: value ? Colors.red : context.appOnSurfaceDim),
      const SizedBox(width: 6),
      Text(value ? 'Yes — registered donor' : 'Not registered',
        style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14,
          color: value ? Colors.red.shade700 : context.appOnSurfaceMuted)),
    ]),
  );
}

// ── Edit-mode rows ────────────────────────────────────────────────────────────
class _EditRow extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final TextInputType type;
  final int maxLines;
  const _EditRow(this.label, this.controller, this.icon,
      {this.type = TextInputType.text, this.maxLines = 1});
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(controller: controller, keyboardType: type, maxLines: maxLines,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon, size: 20), isDense: true)),
  );
}

class _DropdownRow extends StatelessWidget {
  final String label;
  final String? value;
  final List<String> options;
  final IconData icon;
  final ValueChanged<String?> onChanged;
  const _DropdownRow(this.label, this.value, this.options, this.icon, {required this.onChanged});
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<String>(
      value: value,
      isDense: true,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon, size: 20)),
      items: options.map((o) => DropdownMenuItem(value: o, child: Text(o))).toList(),
      onChanged: onChanged,
    ),
  );
}

class _DateRow extends StatelessWidget {
  final String label;
  final DateTime? value;
  final IconData icon;
  final ValueChanged<DateTime> onPick;
  const _DateRow(this.label, this.value, this.icon, {required this.onPick});
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: GestureDetector(
      onTap: () async {
        final d = await showDatePicker(context: context,
          initialDate: value ?? DateTime(1990), firstDate: DateTime(1920), lastDate: DateTime.now());
        if (d != null) onPick(d);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(border: Border.all(color: context.appBorder), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(icon, size: 20, color: context.appOnSurfaceMuted),
          const SizedBox(width: 12),
          Text(value == null ? label : '${value!.day}/${value!.month}/${value!.year}',
            style: TextStyle(fontSize: 15, color: value == null ? context.appOnSurfaceMuted : context.appOnSurface)),
          const Spacer(),
          Icon(Icons.arrow_drop_down, color: context.appOnSurfaceMuted),
        ]),
      ),
    ),
  );
}

class _ToggleRow extends StatelessWidget {
  final String label;
  final bool value;
  final IconData icon;
  final ValueChanged<bool> onChanged;
  const _ToggleRow(this.label, this.value, this.icon, {required this.onChanged});
  @override Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 4),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: value ? Colors.red.shade50 : Colors.grey.shade50,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: value ? Colors.red.shade200 : context.appBorder),
    ),
    child: Row(children: [
      Icon(icon, size: 20, color: value ? Colors.red : context.appOnSurfaceMuted),
      const SizedBox(width: 10),
      Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15))),
      Switch(value: value, onChanged: onChanged, activeThumbColor: Colors.red),
    ]),
  );
}

class _PwField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  const _PwField(this.controller, this.label);
  @override State<_PwField> createState() => _PwFieldState();
}
class _PwFieldState extends State<_PwField> {
  bool _obscure = true;
  @override Widget build(BuildContext context) => TextField(
    controller: widget.controller, obscureText: _obscure,
    decoration: InputDecoration(
      labelText: widget.label, isDense: true,
      prefixIcon: const Icon(Icons.lock_outline, size: 20),
      suffixIcon: IconButton(icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility, size: 18),
        onPressed: () => setState(() => _obscure = !_obscure))),
  );
}

extension _StringX on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
