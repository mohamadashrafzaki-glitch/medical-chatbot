import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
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
            SnackBar(content: Text(AppLocalizations.of(ctx).t('profileUpdated'))),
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
                title: AppLocalizations.of(context).t('personalInformation'),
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
                          _editing
                              ? AppLocalizations.of(context).t('save')
                              : AppLocalizations.of(context).t('edit'),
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
                  child: AppErrorView(message: state.message),
                )
              else
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(0, 16, 0, 32),
                    children: [
                      _SectionCard(
                        title: AppLocalizations.of(context).t('basicDetails'),
                        rows: _editing
                            ? [
                                _EditRow(label: AppLocalizations.of(context).t('firstName'), ctrl: _firstNameCtrl),
                                _EditRow(label: AppLocalizations.of(context).t('lastName'),  ctrl: _lastNameCtrl),
                                _EditRow(label: AppLocalizations.of(context).t('phone'),     ctrl: _phoneCtrl,
                                    keyboard: TextInputType.phone),
                                _EditRow(label: AppLocalizations.of(context).t('dateOfBirth'), ctrl: _dobCtrl,
                                    hint: 'YYYY-MM-DD'),
                              ]
                            : [
                                _InfoRow(label: AppLocalizations.of(context).t('fullName'),
                                    value: _joinName(user)),
                                _InfoRow(label: AppLocalizations.of(context).t('email'), value: user?.email,
                                    trailing: user?.isEmailVerified == true
                                        ? _VerifiedBadge()
                                        : null),
                                _InfoRow(label: AppLocalizations.of(context).t('phone'),       value: user?.phone),
                                _InfoRow(label: AppLocalizations.of(context).t('dateOfBirth'), value: user?.dateOfBirth),
                                if (user?.nationalIdLast4 != null)
                                  _InfoRow(
                                    label: user?.idType == 'ssn' ? 'SSN' : 'National ID',
                                    value: '****${user!.nationalIdLast4}',
                                  )
                                else
                                  _AddIdTile(onSaved: (idNum, idType) {
                                    context.read<ProfileBloc>().add(UpdateProfile({
                                      'nationalIdNumber': idNum,
                                      'idType': idType,
                                    }));
                                  }),
                              ],
                      ),
                      const SizedBox(height: 4),
                      _SectionCard(
                        title: AppLocalizations.of(context).t('demographics'),
                        rows: _editing
                            ? [
                                _EditRow(label: AppLocalizations.of(context).t('gender'),       ctrl: _genderCtrl,
                                    hint: 'male / female / other'),
                                _EditRow(label: AppLocalizations.of(context).t('bloodType'),    ctrl: _bloodCtrl,
                                    hint: 'e.g. A+'),
                                _EditRow(label: AppLocalizations.of(context).t('city'),         ctrl: _cityCtrl),
                                _EditRow(label: AppLocalizations.of(context).t('country'),      ctrl: _countryCtrl),
                                _EditRow(label: AppLocalizations.of(context).t('maritalStatus'), ctrl: _maritalCtrl,
                                    hint: 'single / married / divorced'),
                              ]
                            : [
                                _InfoRow(label: AppLocalizations.of(context).t('gender'),
                                    value: _cap(user?.gender)),
                                _InfoRow(label: AppLocalizations.of(context).t('bloodType'),   value: user?.bloodType),
                                _InfoRow(label: AppLocalizations.of(context).t('city'),        value: user?.city),
                                _InfoRow(label: AppLocalizations.of(context).t('country'),     value: user?.country),
                                _InfoRow(label: AppLocalizations.of(context).t('maritalStatus'),
                                    value: _cap(user?.maritalStatus)),
                              ],
                      ),
                      const SizedBox(height: 4),
                      _SectionCard(
                        title: AppLocalizations.of(context).t('emergencyContact'),
                        rows: _editing
                            ? [
                                _EditRow(label: AppLocalizations.of(context).t('fullName'),      ctrl: _ecNameCtrl,  hint: 'Contact name'),
                                _EditRow(label: AppLocalizations.of(context).t('relationship'),  ctrl: _ecRelCtrl,   hint: 'e.g. Spouse, Parent'),
                                _EditRow(label: AppLocalizations.of(context).t('phone'),         ctrl: _ecPhoneCtrl, hint: '+1 555 000 0000',
                                    keyboard: TextInputType.phone),
                              ]
                            : [
                                _InfoRow(label: AppLocalizations.of(context).t('fullName'),        value: user?.emergencyContactName),
                                _InfoRow(label: AppLocalizations.of(context).t('relationship'),    value: user?.emergencyContactRelationship),
                                _InfoRow(label: AppLocalizations.of(context).t('phone'),           value: user?.emergencyContactPhone),
                              ],
                      ),
                      const SizedBox(height: 4),
                      _SectionCard(
                        title: AppLocalizations.of(context).t('medicalAlerts'),
                        rows: _editing
                            ? [
                                _EditRow(label: AppLocalizations.of(context).t('chronicDiseases'),    ctrl: _chronicCtrl, hint: 'Comma-separated'),
                                _EditRow(label: AppLocalizations.of(context).t('previousOperations'), ctrl: _opsCtrl),
                                _EditRow(label: AppLocalizations.of(context).t('transplants'),        ctrl: _transCtrl),
                                _OrganDonorRow(value: _organDonor, onChanged: (v) => setState(() => _organDonor = v)),
                              ]
                            : [
                                _InfoRow(label: AppLocalizations.of(context).t('chronicDiseases'),    value: user?.chronicDiseases),
                                _InfoRow(label: AppLocalizations.of(context).t('previousOperations'), value: user?.previousOperations),
                                _InfoRow(label: AppLocalizations.of(context).t('transplants'),        value: user?.transplants),
                                _InfoRow(
                                  label: AppLocalizations.of(context).t('organDonor'),
                                  value: user?.organDonor == null ? null : (user!.organDonor! ? 'Yes' : 'No'),
                                ),
                              ],
                      ),
                      if (_editing) ...[
                        const SizedBox(height: 20),
                        GradientButton(
                          label: isLoading
                              ? AppLocalizations.of(context).t('saving')
                              : AppLocalizations.of(context).t('saveChanges'),
                          onTap: isLoading ? null : () => _save(context),
                        ),
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () => setState(() => _editing = false),
                          child: Center(
                            child: Text(AppLocalizations.of(context).t('cancel'),
                                style: const TextStyle(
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
                child: Text(value ?? AppLocalizations.of(context).t('notSet'),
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
        Expanded(
          child: Text(AppLocalizations.of(context).t('organDonor'),
              style: const TextStyle(fontSize: 14, color: AppColors.textLight3, fontWeight: FontWeight.w500)),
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

class _AddIdTile extends StatelessWidget {
  final void Function(String idNum, String idType) onSaved;
  const _AddIdTile({required this.onSaved});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _showSheet(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text('National ID / SSN',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            ),
            Text('+ Add',
                style: TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  void _showSheet(BuildContext context) {
    String selectedType = 'national_id';
    final ctrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24,
            MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: StatefulBuilder(
          builder: (ctx, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Add Government ID',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 16),
              Row(children: [
                _TypeChip(label: 'National ID', selected: selectedType == 'national_id',
                    onTap: () => setState(() => selectedType = 'national_id')),
                const SizedBox(width: 8),
                _TypeChip(label: 'SSN', selected: selectedType == 'ssn',
                    onTap: () => setState(() => selectedType = 'ssn')),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: selectedType == 'ssn' ? 'SSN' : 'National ID Number',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10))),
                  onPressed: () {
                    final v = ctrl.text.trim();
                    if (v.length < 4) return;
                    Navigator.pop(ctx);
                    onSaved(v, selectedType);
                  },
                  child: const Text('Save', style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _TypeChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          border: Border.all(color: selected ? AppColors.primary : AppColors.borderLight),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : AppColors.textSecondary)),
      ),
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
      child: Text(AppLocalizations.of(context).t('verified'),
          style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.success)),
    );
  }
}
