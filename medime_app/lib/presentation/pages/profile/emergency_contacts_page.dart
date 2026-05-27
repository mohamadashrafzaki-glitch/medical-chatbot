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

  final _bloodCtrl    = TextEditingController();
  final _chronicCtrl  = TextEditingController();
  final _opsCtrl      = TextEditingController();
  final _transCtrl    = TextEditingController();
  bool _organDonor    = false;

  @override
  void dispose() {
    _bloodCtrl.dispose();
    _chronicCtrl.dispose();
    _opsCtrl.dispose();
    _transCtrl.dispose();
    super.dispose();
  }

  void _populate(UserProfileDto u) {
    _bloodCtrl.text   = u.bloodType          ?? '';
    _chronicCtrl.text = u.chronicDiseases    ?? '';
    _opsCtrl.text     = u.previousOperations ?? '';
    _transCtrl.text   = u.transplants        ?? '';
    _organDonor       = u.organDonor ?? false;
  }

  void _save(BuildContext ctx) {
    ctx.read<ProfileBloc>().add(UpdateProfile({
      'blood_type':           _bloodCtrl.text.trim(),
      'chronic_diseases':     _chronicCtrl.text.trim(),
      'previous_operations':  _opsCtrl.text.trim(),
      'transplants':          _transCtrl.text.trim(),
      'organ_donor':          _organDonor,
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
            const SnackBar(content: Text('Medical info updated')),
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

        if (!_editing && user != null && _bloodCtrl.text.isEmpty) {
          _populate(user);
        }

        final isLoading = state is ProfileLoading || state is ProfileUpdating;

        return Scaffold(
          backgroundColor: AppColors.bgLight,
          body: Column(
            children: [
              GradientHeader(
                title: 'Emergency & Medical',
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
              else
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(0, 16, 0, 32),
                    children: [
                      // Info banner — emergency contact name/phone managed by admin
                      AppCard(
                        variant: AppCardVariant.info,
                        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.info_outline_rounded,
                                color: Color(0xFF1E40AF), size: 18),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Emergency contact name and phone are managed by your care team via the web portal. You can update your medical alert data below.',
                                style: TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF1E40AF),
                                    fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Primary contact — read-only (no fields in DTO)
                      _SectionCard(
                        title: 'PRIMARY CONTACT',
                        icon: Icons.person_pin_outlined,
                        rows: const [
                          _ReadRow(label: 'Name',         value: null),
                          _ReadRow(label: 'Relationship', value: null),
                          _ReadRow(label: 'Phone',        value: null),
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
                                    label: 'Blood Type',
                                    ctrl: _bloodCtrl,
                                    hint: 'e.g. A+'),
                                _EditRow(
                                    label: 'Chronic Diseases',
                                    ctrl: _chronicCtrl,
                                    hint: 'Comma-separated'),
                                _EditRow(
                                    label: 'Previous Operations',
                                    ctrl: _opsCtrl),
                                _EditRow(
                                    label: 'Transplants',
                                    ctrl: _transCtrl),
                                _OrganDonorRow(
                                  value: _organDonor,
                                  onChanged: (v) =>
                                      setState(() => _organDonor = v),
                                ),
                              ]
                            : [
                                _ReadRow(
                                    label: 'Blood Type',
                                    value: user?.bloodType),
                                _ReadRow(
                                    label: 'Chronic Diseases',
                                    value: user?.chronicDiseases),
                                _ReadRow(
                                    label: 'Previous Operations',
                                    value: user?.previousOperations),
                                _ReadRow(
                                    label: 'Transplants',
                                    value: user?.transplants),
                                _ReadRow(
                                    label: 'Organ Donor',
                                    value: user?.organDonor == null
                                        ? null
                                        : (user!.organDonor! ? 'Yes' : 'No')),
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
            child: Text(value ?? 'Not set',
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
        const Expanded(
          child: Text('Organ Donor',
              style: TextStyle(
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
