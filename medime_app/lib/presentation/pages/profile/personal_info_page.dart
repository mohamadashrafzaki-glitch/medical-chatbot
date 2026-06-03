import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/user_profile_dto.dart';
import '../../../data/repositories/user_repository.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/profile/profile_bloc.dart';
import '../../widgets/widgets.dart';

class PersonalInfoPage extends StatelessWidget {
  const PersonalInfoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProfileBloc(GetIt.I<UserRepository>())..add(LoadProfile()),
      child: const _PersonalInfoView(),
    );
  }
}

class _PersonalInfoView extends StatefulWidget {
  const _PersonalInfoView();

  @override
  State<_PersonalInfoView> createState() => _PersonalInfoViewState();
}

class _PersonalInfoViewState extends State<_PersonalInfoView> {
  bool _editing = false;

  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl  = TextEditingController();
  final _phoneCtrl     = TextEditingController();
  final _dobCtrl       = TextEditingController();
  final _genderCtrl    = TextEditingController();
  final _bloodCtrl     = TextEditingController();
  final _cityCtrl      = TextEditingController();
  final _countryCtrl   = TextEditingController();
  final _maritalCtrl   = TextEditingController();
  final _ecNameCtrl    = TextEditingController();
  final _ecRelCtrl     = TextEditingController();
  final _ecPhoneCtrl   = TextEditingController();
  final _chronicCtrl   = TextEditingController();
  final _opsCtrl       = TextEditingController();
  final _transCtrl     = TextEditingController();
  bool _organDonor     = false;

  @override
  void dispose() {
    for (final c in [
      _firstNameCtrl, _lastNameCtrl, _phoneCtrl, _dobCtrl,
      _genderCtrl, _bloodCtrl, _cityCtrl, _countryCtrl, _maritalCtrl,
      _ecNameCtrl, _ecRelCtrl, _ecPhoneCtrl,
      _chronicCtrl, _opsCtrl, _transCtrl,
    ]) { c.dispose(); }
    super.dispose();
  }

  void _populate(UserProfileDto u) {
    _firstNameCtrl.text = u.firstName ?? '';
    _lastNameCtrl.text  = u.lastName  ?? '';
    _phoneCtrl.text     = u.phone     ?? '';
    _dobCtrl.text       = u.dateOfBirth ?? '';
    _genderCtrl.text    = u.gender    ?? '';
    _bloodCtrl.text     = u.bloodType ?? '';
    _cityCtrl.text      = u.city      ?? '';
    _countryCtrl.text   = u.country   ?? '';
    _maritalCtrl.text   = u.maritalStatus ?? '';
    _ecNameCtrl.text    = u.emergencyContactName         ?? '';
    _ecRelCtrl.text     = u.emergencyContactRelationship ?? '';
    _ecPhoneCtrl.text   = u.emergencyContactPhone        ?? '';
    _chronicCtrl.text   = u.chronicDiseases              ?? '';
    _opsCtrl.text       = u.previousOperations           ?? '';
    _transCtrl.text     = u.transplants                  ?? '';
    _organDonor         = u.organDonor                   ?? false;
  }

  void _save(BuildContext ctx) {
    ctx.read<ProfileBloc>().add(UpdateProfile({
      'firstName':     _firstNameCtrl.text.trim(),
      'lastName':      _lastNameCtrl.text.trim(),
      'phone':         _phoneCtrl.text.trim(),
      'dateOfBirth':   _dobCtrl.text.trim(),
      'gender':        _genderCtrl.text.trim().toLowerCase(),
      'bloodType':     _bloodCtrl.text.trim(),
      'city':          _cityCtrl.text.trim(),
      'country':       _countryCtrl.text.trim(),
      'maritalStatus':               _maritalCtrl.text.trim().toLowerCase(),
      'emergencyContactName':         _ecNameCtrl.text.trim(),
      'emergencyContactRelationship': _ecRelCtrl.text.trim(),
      'emergencyContactPhone':        _ecPhoneCtrl.text.trim(),
      'chronicDiseases':              _chronicCtrl.text.trim(),
      'previousOperations':           _opsCtrl.text.trim(),
      'transplants':                  _transCtrl.text.trim(),
      'organDonor':                   _organDonor,
    }));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProfileBloc, ProfileState>(
      listenWhen: (_, s) => s is ProfileUpdated || s is ProfileError,
      listener: (ctx, state) {
        if (state is ProfileUpdated) {
          setState(() => _editing = false);
          ScaffoldMessenger.of(ctx).showSnackBar(
            const SnackBar(content: Text('Profile updated')),
          );
          // Refresh auth user so header shows new name
          GetIt.I<AuthBloc>().add(CheckAuthStatus());
        } else if (state is ProfileError) {
          ScaffoldMessenger.of(ctx).showSnackBar(
            SnackBar(content: Text(state.message)),
          );
        }
      },
      builder: (context, state) {
        UserProfileDto? user;
        if (state is ProfileLoaded)   user = state.profile;
        if (state is ProfileUpdating) user = state.profile;
        if (state is ProfileUpdated)  user = state.profile;

        // Pre-fill controllers once on first load
        if (!_editing && user != null &&
            _firstNameCtrl.text.isEmpty && user.firstName != null) {
          _populate(user);
        }

        final isLoading = state is ProfileLoading || state is ProfileUpdating;

        return Scaffold(
          backgroundColor: AppColors.bgLight,
          body: Column(
            children: [
              GradientHeader(
                title: 'Personal Information',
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
                trailing: isLoading
                    ? const SizedBox(
                        width: 20, height: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : GestureDetector(
                        onTap: () {
                          if (_editing) {
                            _save(context);
                          } else {
                            if (user != null) _populate(user);
                            setState(() => _editing = true);
                          }
                        },
                        child: Text(
                          _editing ? 'Save' : 'Edit',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
              ),
              if (isLoading && user == null)
                const Expanded(
                    child: Center(child: CircularProgressIndicator()))
              else if (state is ProfileError && user == null)
                Expanded(
                  child: Center(
                    child: Text(state.message,
                        style: const TextStyle(color: AppColors.textLight3)),
                  ),
                )
              else
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(0, 16, 0, 32),
                    children: [
                      _SectionCard(
                        title: 'BASIC DETAILS',
                        rows: _editing
                            ? [
                                _EditRow(label: 'First Name', ctrl: _firstNameCtrl),
                                _EditRow(label: 'Last Name',  ctrl: _lastNameCtrl),
                                _EditRow(label: 'Phone',      ctrl: _phoneCtrl,
                                    keyboard: TextInputType.phone),
                                _EditRow(label: 'Date of Birth', ctrl: _dobCtrl,
                                    hint: 'YYYY-MM-DD'),
                              ]
                            : [
                                _InfoRow(label: 'Full Name',
                                    value: _joinName(user)),
                                _InfoRow(label: 'Email', value: user?.email,
                                    trailing: user?.isEmailVerified == true
                                        ? _VerifiedBadge()
                                        : null),
                                _InfoRow(label: 'Phone',       value: user?.phone),
                                _InfoRow(label: 'Date of Birth', value: user?.dateOfBirth),
                              ],
                      ),
                      const SizedBox(height: 4),
                      _SectionCard(
                        title: 'DEMOGRAPHICS',
                        rows: _editing
                            ? [
                                _EditRow(label: 'Gender',       ctrl: _genderCtrl,
                                    hint: 'male / female / other'),
                                _EditRow(label: 'Blood Type',   ctrl: _bloodCtrl,
                                    hint: 'e.g. A+'),
                                _EditRow(label: 'City',         ctrl: _cityCtrl),
                                _EditRow(label: 'Country',      ctrl: _countryCtrl),
                                _EditRow(label: 'Marital Status', ctrl: _maritalCtrl,
                                    hint: 'single / married / divorced'),
                              ]
                            : [
                                _InfoRow(label: 'Gender',
                                    value: _cap(user?.gender)),
                                _InfoRow(label: 'Blood Type',   value: user?.bloodType),
                                _InfoRow(label: 'City',         value: user?.city),
                                _InfoRow(label: 'Country',      value: user?.country),
                                _InfoRow(label: 'Marital Status',
                                    value: _cap(user?.maritalStatus)),
                              ],
                      ),
                      const SizedBox(height: 4),
                      _SectionCard(
                        title: 'EMERGENCY CONTACT',
                        rows: _editing
                            ? [
                                _EditRow(label: 'Name',         ctrl: _ecNameCtrl,  hint: 'Contact name'),
                                _EditRow(label: 'Relationship', ctrl: _ecRelCtrl,   hint: 'e.g. Spouse, Parent'),
                                _EditRow(label: 'Phone',        ctrl: _ecPhoneCtrl, hint: '+1 555 000 0000',
                                    keyboard: TextInputType.phone),
                              ]
                            : [
                                _InfoRow(label: 'Name',         value: user?.emergencyContactName),
                                _InfoRow(label: 'Relationship', value: user?.emergencyContactRelationship),
                                _InfoRow(label: 'Phone',        value: user?.emergencyContactPhone),
                              ],
                      ),
                      const SizedBox(height: 4),
                      _SectionCard(
                        title: 'MEDICAL ALERTS',
                        rows: _editing
                            ? [
                                _EditRow(label: 'Chronic Diseases',    ctrl: _chronicCtrl, hint: 'Comma-separated'),
                                _EditRow(label: 'Previous Operations', ctrl: _opsCtrl),
                                _EditRow(label: 'Transplants',         ctrl: _transCtrl),
                                _OrganDonorRow(value: _organDonor, onChanged: (v) => setState(() => _organDonor = v)),
                              ]
                            : [
                                _InfoRow(label: 'Chronic Diseases',    value: user?.chronicDiseases),
                                _InfoRow(label: 'Previous Operations', value: user?.previousOperations),
                                _InfoRow(label: 'Transplants',         value: user?.transplants),
                                _InfoRow(
                                  label: 'Organ Donor',
                                  value: user?.organDonor == null ? null : (user!.organDonor! ? 'Yes' : 'No'),
                                ),
                              ],
                      ),
                      if (_editing) ...[
                        const SizedBox(height: 20),
                        GradientButton(
                          label: isLoading ? 'Saving…' : 'Save Changes',
                          onTap: isLoading ? null : () => _save(context),
                        ),
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () => setState(() => _editing = false),
                          child: const Center(
                            child: Text('Cancel',
                                style: TextStyle(
                                    fontSize: 14, color: AppColors.textLight3)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  String? _joinName(UserProfileDto? u) {
    if (u == null) return null;
    final parts = [u.firstName, u.lastName]
        .where((p) => p != null && p.isNotEmpty)
        .join(' ');
    return parts.isEmpty ? null : parts;
  }

  String? _cap(String? v) {
    if (v == null || v.isEmpty) return null;
    return v[0].toUpperCase() + v.substring(1);
  }
}

// ─── Section card ─────────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final String title;
  final List<Widget> rows;
  const _SectionCard({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(title,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                    letterSpacing: 0.6)),
          ),
          const Divider(height: 1, color: AppColors.borderLight),
          ...rows,
        ],
      ),
    );
  }
}

// ─── Read-only info row ───────────────────────────────────────────────────────

class _InfoRow extends StatelessWidget {
  final String label;
  final String? value;
  final Widget? trailing;
  const _InfoRow({required this.label, this.value, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(
            flex: 2,
            child: Text(label,
                style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textLight3,
                    fontWeight: FontWeight.w500)),
          ),
          Expanded(
            flex: 3,
            child: Row(children: [
              Expanded(
                child: Text(value ?? 'Not set',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: value != null
                            ? AppColors.textLight1
                            : AppColors.textLight3),
                    textAlign: TextAlign.end),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 6), trailing!
              ],
            ]),
          ),
        ]),
      ),
      const Divider(height: 1, indent: 16, color: AppColors.borderLight),
    ]);
  }
}

// ─── Editable row ─────────────────────────────────────────────────────────────

class _EditRow extends StatelessWidget {
  final String label;
  final TextEditingController ctrl;
  final String? hint;
  final TextInputType keyboard;
  const _EditRow({
    required this.label,
    required this.ctrl,
    this.hint,
    this.keyboard = TextInputType.text,
  });

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textLight3,
                    fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: TextField(
              controller: ctrl,
              keyboardType: keyboard,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textLight1),
              textAlign: TextAlign.end,
              decoration: InputDecoration(
                hintText: hint,
                hintStyle:
                    const TextStyle(fontSize: 13, color: AppColors.textLight3),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ]),
      ),
      const Divider(height: 1, indent: 16, color: AppColors.borderLight),
    ]);
  }
}

// ─── Verified badge ───────────────────────────────────────────────────────────

class _OrganDonorRow extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const _OrganDonorRow({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(children: [
        const Expanded(
          child: Text('Organ Donor',
              style: TextStyle(fontSize: 14, color: AppColors.textLight3, fontWeight: FontWeight.w500)),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeColor: AppColors.teal,
          activeTrackColor: AppColors.teal.withOpacity(0.3),
          inactiveThumbColor: AppColors.textLight3,
          inactiveTrackColor: AppColors.borderLight,
        ),
      ]),
    );
  }
}

class _VerifiedBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.success.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text('Verified',
          style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.success)),
    );
  }
}
