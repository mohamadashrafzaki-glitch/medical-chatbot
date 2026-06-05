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

class EmergencyContactsPage extends StatelessWidget {
  const EmergencyContactsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProfileBloc(GetIt.I<UserRepository>())..add(LoadProfile()),
      child: const _EmergencyContactsView(),
    );
  }
}

class _EmergencyContactsView extends StatefulWidget {
  const _EmergencyContactsView();

  @override
  State<_EmergencyContactsView> createState() =>
      _EmergencyContactsViewState();
}

class _EmergencyContactsViewState extends State<_EmergencyContactsView> {
  bool _editing = false;

  final _ecNameCtrl    = TextEditingController();
  final _ecRelCtrl     = TextEditingController();
  final _ecPhoneCtrl   = TextEditingController();
  final _bloodCtrl     = TextEditingController();
  final _chronicCtrl   = TextEditingController();
  final _opsCtrl       = TextEditingController();
  final _transCtrl     = TextEditingController();
  bool _organDonor     = false;

  @override
  void dispose() {
    _ecNameCtrl.dispose();
    _ecRelCtrl.dispose();
    _ecPhoneCtrl.dispose();
    _bloodCtrl.dispose();
    _chronicCtrl.dispose();
    _opsCtrl.dispose();
    _transCtrl.dispose();
    super.dispose();
  }

  void _populate(UserProfileDto u) {
    _ecNameCtrl.text  = u.emergencyContactName         ?? '';
    _ecRelCtrl.text   = u.emergencyContactRelationship ?? '';
    _ecPhoneCtrl.text = u.emergencyContactPhone        ?? '';
    _bloodCtrl.text   = u.bloodType                    ?? '';
    _chronicCtrl.text = u.chronicDiseases              ?? '';
    _opsCtrl.text     = u.previousOperations           ?? '';
    _transCtrl.text   = u.transplants                  ?? '';
    _organDonor       = u.organDonor                   ?? false;
  }

  void _save(BuildContext ctx) {
    ctx.read<ProfileBloc>().add(UpdateProfile({
      'emergencyContactName':        _ecNameCtrl.text.trim(),
      'emergencyContactRelationship': _ecRelCtrl.text.trim(),
      'emergencyContactPhone':       _ecPhoneCtrl.text.trim(),
      'bloodType':                   _bloodCtrl.text.trim(),
      'chronicDiseases':             _chronicCtrl.text.trim(),
      'previousOperations':          _opsCtrl.text.trim(),
      'transplants':                 _transCtrl.text.trim(),
      'organDonor':                  _organDonor,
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
            SnackBar(content: Text(AppLocalizations.of(ctx).t('emergencyContactsUpdated'))),
          );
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

        if (!_editing && user != null && _ecNameCtrl.text.isEmpty && _bloodCtrl.text.isEmpty) {
          _populate(user);
        }

        final isLoading = state is ProfileLoading || state is ProfileUpdating;
        final l10n = AppLocalizations.of(context);

        return Scaffold(
          backgroundColor: AppColors.bgLight,
          body: Column(
            children: [
              GradientHeader(
                title: 'Emergency & Medical',
                leading: GestureDetector(
                  onTap: () => context.pop(),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.arrow_back_ios_new_rounded,
                          color: Colors.white, size: 18),
                      const SizedBox(width: 4),
                      Text(l10n.t('back'),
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
                          _editing ? l10n.t('save') : l10n.t('edit'),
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
              else
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(0, 16, 0, 32),
                    children: [
                      // Primary contact — editable
                      _SectionCard(
                        title: 'PRIMARY CONTACT',
                        icon: Icons.person_pin_outlined,
                        rows: _editing
                            ? [
                                _EditRow(
                                    label: l10n.t('fullName'),
                                    ctrl: _ecNameCtrl,
                                    hint: 'Contact name'),
                                _EditRow(
                                    label: l10n.t('relationship'),
                                    ctrl: _ecRelCtrl,
                                    hint: 'e.g. Spouse, Parent'),
                                _EditRow(
                                    label: l10n.t('phone'),
                                    ctrl: _ecPhoneCtrl,
                                    hint: '+1 555 000 0000'),
                              ]
                            : [
                                _ReadRow(
                                    label: l10n.t('fullName'),
                                    value: user?.emergencyContactName),
                                _ReadRow(
                                    label: l10n.t('relationship'),
                                    value: user?.emergencyContactRelationship),
                                _ReadRow(
                                    label: l10n.t('phone'),
                                    value: user?.emergencyContactPhone),
                              ],
                      ),
                      const SizedBox(height: 8),

                      // Medical alerts — editable
                      _SectionCard(
                        title: 'MEDICAL ALERTS',
                        icon: Icons.medical_information_outlined,
                        rows: _editing
                            ? [
                                _EditRow(
                                    label: l10n.t('bloodType'),
                                    ctrl: _bloodCtrl,
                                    hint: 'e.g. A+'),
                                _EditRow(
                                    label: l10n.t('chronicDiseases'),
                                    ctrl: _chronicCtrl,
                                    hint: 'Comma-separated'),
                                _EditRow(
                                    label: l10n.t('previousOperations'),
                                    ctrl: _opsCtrl),
                                _EditRow(
                                    label: l10n.t('transplants'),
                                    ctrl: _transCtrl),
                                _OrganDonorRow(
                                  value: _organDonor,
                                  onChanged: (v) =>
                                      setState(() => _organDonor = v),
                                ),
                              ]
                            : [
                                _ReadRow(
                                    label: l10n.t('bloodType'),
                                    value: user?.bloodType),
                                _ReadRow(
                                    label: l10n.t('chronicDiseases'),
                                    value: user?.chronicDiseases),
                                _ReadRow(
                                    label: l10n.t('previousOperations'),
                                    value: user?.previousOperations),
                                _ReadRow(
                                    label: l10n.t('transplants'),
                                    value: user?.transplants),
                                _ReadRow(
                                    label: l10n.t('organDonor'),
                                    value: user?.organDonor == null
                                        ? null
                                        : (user!.organDonor! ? 'Yes' : 'No')),
                              ],
                      ),

                      if (_editing) ...[
                        const SizedBox(height: 20),
                        GradientButton(
                          label: isLoading ? l10n.t('saving') : l10n.t('saveChanges'),
                          onTap: isLoading ? null : () => _save(context),
                        ),
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () => setState(() => _editing = false),
                          child: Center(
                            child: Text(l10n.t('cancel'),
                                style: TextStyle(
                                    fontSize: 14,
                                    color: AppColors.textLight3)),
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
}

// ─── Section card ─────────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> rows;
  const _SectionCard(
      {required this.title, required this.icon, required this.rows});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(children: [
              Icon(icon, color: AppColors.primary, size: 16),
              const SizedBox(width: 8),
              Text(title,
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                      letterSpacing: 0.5)),
            ]),
          ),
          const Divider(height: 1, color: AppColors.borderLight),
          ...rows,
        ],
      ),
    );
  }
}

// ─── Read-only row ────────────────────────────────────────────────────────────

class _ReadRow extends StatelessWidget {
  final String label;
  final String? value;
  const _ReadRow({required this.label, this.value});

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
            child: Text(value ?? AppLocalizations.of(context).t('notSet'),
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: value != null
                        ? AppColors.textLight1
                        : AppColors.textLight3),
                textAlign: TextAlign.end),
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
  const _EditRow({required this.label, required this.ctrl, this.hint});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox(
            width: 130,
            child: Text(label,
                style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textLight3,
                    fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: TextField(
              controller: ctrl,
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

// ─── Organ donor toggle row ───────────────────────────────────────────────────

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
              style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textLight3,
                  fontWeight: FontWeight.w500)),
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
