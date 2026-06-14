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
import '../../../core/constants/profile_constants.dart';
import '../../../core/constants/medical_constants.dart';
import '../../../core/data/countries_cities.dart';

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
  final _ecNameCtrl    = TextEditingController();
  final _ecPhoneCtrl   = TextEditingController();
  final _opsCtrl       = TextEditingController();
  final _transCtrl     = TextEditingController();
  bool _organDonor     = false;

  String? _gender;
  String? _bloodType;
  String? _city;
  String? _country;
  String? _maritalStatus;
  Set<String> _selectedConditions = {};
  String? _ecRel;

  @override
  void dispose() {
    for (final c in [
      _firstNameCtrl, _lastNameCtrl, _phoneCtrl, _dobCtrl,
      _ecNameCtrl, _ecPhoneCtrl,
      _opsCtrl, _transCtrl,
    ]) { c.dispose(); }
    super.dispose();
  }

  String? _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return raw.length >= 10 ? raw.substring(0, 10) : raw;
  }

  void _populate(UserProfileDto u) {
    _firstNameCtrl.text = u.firstName ?? '';
    _lastNameCtrl.text  = u.lastName  ?? '';
    _phoneCtrl.text     = u.phone     ?? '';
    _dobCtrl.text       = _formatDate(u.dateOfBirth) ?? '';
    _gender             = u.gender;
    _bloodType          = u.bloodType;
    _city               = u.city;
    _country            = u.country;
    _maritalStatus      = u.maritalStatus;
    _ecNameCtrl.text    = u.emergencyContactName         ?? '';
    _ecRel              = u.emergencyContactRelationship;
    _ecPhoneCtrl.text   = u.emergencyContactPhone        ?? '';
    _selectedConditions = (u.chronicDiseases ?? '').split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toSet();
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
      'gender':        _gender ?? '',
      'bloodType':     _bloodType ?? '',
      'city':          _city ?? '',
      'country':       _country ?? '',
      'maritalStatus':               _maritalStatus ?? '',
      'emergencyContactName':         _ecNameCtrl.text.trim(),
      'emergencyContactRelationship': _ecRel ?? '',
      'emergencyContactPhone':        _ecPhoneCtrl.text.trim(),
      'chronicDiseases':              _selectedConditions.join(', '),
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
                                _DatePickerRow(label: AppLocalizations.of(context).t('dateOfBirth'), ctrl: _dobCtrl),
                              ]
                            : [
                                _InfoRow(label: AppLocalizations.of(context).t('fullName'),
                                    value: _joinName(user)),
                                _InfoRow(label: AppLocalizations.of(context).t('email'), value: user?.email,
                                    trailing: user?.isEmailVerified == true
                                        ? _VerifiedBadge()
                                        : null),
                                _InfoRow(label: AppLocalizations.of(context).t('phone'),       value: user?.phone),
                                _InfoRow(label: AppLocalizations.of(context).t('dateOfBirth'), value: _formatDate(user?.dateOfBirth)),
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
                                _SelectRow(
                                  label: AppLocalizations.of(context).t('gender'),
                                  value: _gender,
                                  options: kGenderOptions,
                                  displayLabel: (v) => v[0].toUpperCase() + v.substring(1),
                                  onChanged: (v) => setState(() => _gender = v),
                                ),
                                _ChipGroupRow(
                                  label: AppLocalizations.of(context).t('bloodType'),
                                  options: kBloodTypes,
                                  selected: _bloodType,
                                  onChanged: (v) => setState(() => _bloodType = v),
                                ),
                                _SelectRow(
                                  label: AppLocalizations.of(context).t('country'),
                                  value: _country,
                                  options: sortedCountries,
                                  onChanged: (v) => setState(() {
                                    _country = v;
                                    _city = null;
                                  }),
                                ),
                                _CascadedCityRow(
                                  label: AppLocalizations.of(context).t('city'),
                                  country: _country,
                                  selected: _city,
                                  onChanged: (v) => setState(() => _city = v),
                                ),
                                _SelectRow(
                                  label: AppLocalizations.of(context).t('maritalStatus'),
                                  value: _maritalStatus,
                                  options: kMaritalStatusOptions,
                                  displayLabel: (v) => v[0].toUpperCase() + v.substring(1),
                                  onChanged: (v) => setState(() => _maritalStatus = v),
                                ),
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
                                _SelectRow(
                                  label: AppLocalizations.of(context).t('relationship'),
                                  value: _ecRel,
                                  options: kRelationshipTypes,
                                  onChanged: (v) => setState(() => _ecRel = v),
                                ),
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
                                _MultiChipRow(
                                  label: AppLocalizations.of(context).t('chronicDiseases'),
                                  allOptions: kChronicConditions,
                                  selected: _selectedConditions,
                                  onChanged: (v) => setState(() => _selectedConditions = v),
                                ),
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

// ─── Date picker row ──────────────────────────────────────────────────────────

class _DatePickerRow extends StatelessWidget {
  final String label;
  final TextEditingController ctrl;
  const _DatePickerRow({required this.label, required this.ctrl});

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
            child: GestureDetector(
              onTap: () async {
                final initial = DateTime.tryParse(ctrl.text) ?? DateTime(2000);
                final picked = await showDatePicker(
                  context: context,
                  initialDate: initial,
                  firstDate: DateTime(1900),
                  lastDate: DateTime.now(),
                );
                if (picked != null) {
                  ctrl.text =
                      '${picked.year.toString().padLeft(4, '0')}-'
                      '${picked.month.toString().padLeft(2, '0')}-'
                      '${picked.day.toString().padLeft(2, '0')}';
                }
              },
              child: AbsorbPointer(
                child: TextField(
                  controller: ctrl,
                  readOnly: true,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textLight1),
                  textAlign: TextAlign.end,
                  decoration: const InputDecoration(
                    hintText: 'Select date',
                    hintStyle: TextStyle(fontSize: 13, color: AppColors.textLight3),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    suffixIcon: Icon(Icons.calendar_today_outlined,
                        size: 16, color: AppColors.textLight3),
                  ),
                ),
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

// ─── Select row (single-value dropdown) ──────────────────────────────────────

class _SelectRow extends StatelessWidget {
  final String label;
  final String? value;
  final List<String> options;
  final String Function(String)? displayLabel;
  final ValueChanged<String?> onChanged;

  const _SelectRow({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.displayLabel,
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
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: (value != null && options.contains(value)) ? value : null,
                hint: Text('Select',
                    style: TextStyle(fontSize: 13, color: AppColors.textLight3)),
                isExpanded: true,
                alignment: AlignmentDirectional.centerEnd,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textLight1),
                icon: const Icon(Icons.arrow_drop_down,
                    color: AppColors.textLight3, size: 20),
                items: options
                    .map((o) => DropdownMenuItem(
                          value: o,
                          child: Text(
                            displayLabel != null ? displayLabel!(o) : o,
                            textAlign: TextAlign.end,
                          ),
                        ))
                    .toList(),
                onChanged: onChanged,
              ),
            ),
          ),
        ]),
      ),
      const Divider(height: 1, indent: 16, color: AppColors.borderLight),
    ]);
  }
}

// ─── Single-select chip row (blood type) ──────────────────────────────────────

class _ChipGroupRow extends StatelessWidget {
  final String label;
  final List<String> options;
  final String? selected;
  final ValueChanged<String?> onChanged;

  const _ChipGroupRow({
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textLight3,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: options.map((o) {
              final isSelected = o == selected;
              return GestureDetector(
                onTap: () => onChanged(isSelected ? null : o),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary.withOpacity(0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: isSelected ? AppColors.primary : AppColors.borderLight,
                        width: isSelected ? 2 : 1.5),
                  ),
                  child: Text(o,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? AppColors.primary : AppColors.textLight2)),
                ),
              );
            }).toList(),
          ),
        ]),
      ),
      const Divider(height: 1, indent: 16, color: AppColors.borderLight),
    ]);
  }
}

// ─── Cascaded city dropdown ───────────────────────────────────────────────────

class _CascadedCityRow extends StatelessWidget {
  final String label;
  final String? country;
  final String? selected;
  final ValueChanged<String?> onChanged;

  const _CascadedCityRow({
    required this.label,
    required this.country,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cities = country != null ? (countryCities[country] ?? []) : <String>[];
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
            child: cities.isEmpty
                ? Text(
                    country == null ? 'Select country first' : 'No cities',
                    style: const TextStyle(fontSize: 13, color: AppColors.textLight3),
                    textAlign: TextAlign.end,
                  )
                : DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: (selected != null && cities.contains(selected))
                          ? selected
                          : null,
                      hint: Text('Select',
                          style: TextStyle(
                              fontSize: 13, color: AppColors.textLight3)),
                      isExpanded: true,
                      alignment: AlignmentDirectional.centerEnd,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textLight1),
                      icon: const Icon(Icons.arrow_drop_down,
                          color: AppColors.textLight3, size: 20),
                      items: cities
                          .map((c) => DropdownMenuItem(
                                value: c,
                                child: Text(c, textAlign: TextAlign.end),
                              ))
                          .toList(),
                      onChanged: onChanged,
                    ),
                  ),
          ),
        ]),
      ),
      const Divider(height: 1, indent: 16, color: AppColors.borderLight),
    ]);
  }
}

// ─── Multi-select chip row (chronic conditions) ───────────────────────────────

class _MultiChipRow extends StatelessWidget {
  final String label;
  final List<String> allOptions;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  const _MultiChipRow({
    required this.label,
    required this.allOptions,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textLight3,
                    fontWeight: FontWeight.w500)),
            const Spacer(),
            GestureDetector(
              onTap: () => _showPickerSheet(context),
              child: Text('Edit',
                  style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600)),
            ),
          ]),
          if (selected.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: selected.map((s) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primary.withOpacity(0.4)),
                ),
                child: Text(s,
                    style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600)),
              )).toList(),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('None selected — tap Edit to add',
                  style: const TextStyle(fontSize: 12, color: AppColors.textLight3)),
            ),
        ]),
      ),
      const Divider(height: 1, indent: 16, color: AppColors.borderLight),
    ]);
  }

  void _showPickerSheet(BuildContext context) {
    Set<String> draft = Set.from(selected);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, sc) => StatefulBuilder(
          builder: (ctx, setState) => Column(
            children: [
              const SizedBox(height: 16),
              Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                      color: AppColors.borderLight,
                      borderRadius: BorderRadius.circular(2))),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700,
                          color: AppColors.textLight1)),
                  const Spacer(),
                  GestureDetector(
                    onTap: () { Navigator.pop(ctx); onChanged(draft); },
                    child: Text('Done',
                        style: const TextStyle(
                            fontSize: 14, color: AppColors.primary,
                            fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
              const Divider(height: 1, color: AppColors.borderLight),
              Expanded(
                child: ListView.builder(
                  controller: sc,
                  itemCount: allOptions.length,
                  itemBuilder: (_, i) {
                    final opt = allOptions[i];
                    final sel = draft.contains(opt);
                    return CheckboxListTile(
                      value: sel,
                      title: Text(opt,
                          style: const TextStyle(
                              fontSize: 14, color: AppColors.textLight1)),
                      activeColor: AppColors.primary,
                      checkboxShape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4)),
                      onChanged: (_) => setState(() =>
                          sel ? draft.remove(opt) : draft.add(opt)),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
