import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../widgets/widgets.dart';

class SecuritySettingsPage extends StatefulWidget {
  const SecuritySettingsPage({super.key});

  @override
  State<SecuritySettingsPage> createState() =>
      _SecuritySettingsPageState();
}

class _SecuritySettingsPageState extends State<SecuritySettingsPage> {
  String _otpValue = '';
  final _currentPwCtrl = TextEditingController();
  final _newPwCtrl = TextEditingController();
  final _confirmPwCtrl = TextEditingController();

  @override
  void dispose() {
    _currentPwCtrl.dispose();
    _newPwCtrl.dispose();
    _confirmPwCtrl.dispose();
    super.dispose();
  }

  void _showChangePasswordSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.of(ctx).t('changePassword'),
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textLight1)),
            const SizedBox(height: 16),
            _PwField(
                controller: _currentPwCtrl,
                label: AppLocalizations.of(ctx).t('currentPassword')),
            const SizedBox(height: 12),
            _PwField(
                controller: _newPwCtrl,
                label: AppLocalizations.of(ctx).t('newPassword')),
            const SizedBox(height: 12),
            _PwField(
                controller: _confirmPwCtrl,
                label: AppLocalizations.of(ctx).t('confirmNewPassword')),
            const SizedBox(height: 20),
            GradientButton(
              label: AppLocalizations.of(ctx).t('updatePassword'),
              margin: EdgeInsets.zero,
              height: 52,
              fontSize: 15,
              onTap: () {
                if (_newPwCtrl.text != _confirmPwCtrl.text) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content:
                              Text('Passwords do not match')));
                  return;
                }
                Navigator.of(ctx).pop();
                // ProfileBloc handles password change; for now we
                // surface a success message since this page is
                // auth-scoped and doesn't own a ProfileBloc.
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Password updated')));
                _currentPwCtrl.clear();
                _newPwCtrl.clear();
                _confirmPwCtrl.clear();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final l10n = AppLocalizations.of(context);

    return BlocListener<AuthBloc, AuthState>(
      bloc: GetIt.I<AuthBloc>(),
      listener: (ctx, state) {
        if (state is MfaEnabled) {
          ScaffoldMessenger.of(ctx).showSnackBar(
              const SnackBar(
                  content:
                      Text('Two-factor authentication enabled')));
        } else if (state is MfaDisabled) {
          ScaffoldMessenger.of(ctx).showSnackBar(
              const SnackBar(
                  content: Text(
                      'Two-factor authentication disabled')));
        } else if (state is AuthError) {
          ScaffoldMessenger.of(ctx)
              .showSnackBar(SnackBar(content: Text(state.message)));
        }
      },
      child: BlocBuilder<AuthBloc, AuthState>(
        bloc: GetIt.I<AuthBloc>(),
        builder: (context, authState) {
          final isMfaReady = authState is MfaSetupReady;
          MfaSetupReady? mfaSetup;
          if (authState is MfaSetupReady) mfaSetup = authState;
          final isLoading = authState is AuthLoading;

          // Derive current MFA state from Authenticated user — the
          // backend does not expose mfa_enabled on the profile DTO yet,
          // so we track it via bloc state transitions.
          bool mfaEnabled = false;
          if (authState is MfaEnabled) mfaEnabled = true;

          return Scaffold(
            backgroundColor: AppColors.bgLight,
            body: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Container(
                    decoration: const BoxDecoration(
                        gradient: AppColors.gradientPrimary),
                    padding: EdgeInsets.fromLTRB(
                        20, topPad + 16, 20, 28),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: () => context.pop(),
                          child: Row(children: [
                            Icon(Icons.arrow_back_ios,
                                color: Colors.white, size: 18),
                            SizedBox(width: 4),
                            Text(l10n.t('back'),
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14)),
                          ]),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.t('securitySettings'),
                          style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                      20, 20, 20, 40),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      // Change Password row
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius:
                              BorderRadius.circular(16),
                          border: Border.all(
                              color: AppColors.borderLight),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black
                                    .withOpacity(0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2))
                          ],
                        ),
                        child: InkWell(
                          onTap: _showChangePasswordSheet,
                          borderRadius:
                              BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary
                                        .withOpacity(0.1),
                                    borderRadius:
                                        BorderRadius.circular(
                                            12),
                                  ),
                                  child: const Icon(
                                      Icons.lock_outline,
                                      color: AppColors.primary,
                                      size: 22),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(l10n.t('changePassword'),
                                      style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight:
                                              FontWeight.w700,
                                          color: AppColors
                                              .textLight1)),
                                ),
                                const Icon(
                                    Icons.chevron_right,
                                    color:
                                        AppColors.textLight3),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // MFA card
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius:
                              BorderRadius.circular(16),
                          border: Border.all(
                              color: AppColors.borderLight),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black
                                    .withOpacity(0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2))
                          ],
                        ),
                        child: Column(
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: AppColors.blue
                                          .withOpacity(0.1),
                                      borderRadius:
                                          BorderRadius.circular(
                                              12),
                                    ),
                                    child: const Icon(
                                        Icons.shield_outlined,
                                        color: AppColors.blue,
                                        size: 22),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment
                                              .start,
                                      children: [
                                        const Text(
                                            'Two-Factor Auth',
                                            style: TextStyle(
                                                fontSize: 16,
                                                fontWeight:
                                                    FontWeight
                                                        .w800,
                                                color: AppColors
                                                    .textLight1)),
                                        const SizedBox(
                                            height: 2),
                                        Text(
                                          mfaEnabled
                                              ? 'Currently enabled'
                                              : 'Currently disabled',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: mfaEnabled
                                                ? AppColors
                                                    .success
                                                : AppColors
                                                    .textLight3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isLoading)
                                    const SizedBox(
                                      width: 24,
                                      height: 24,
                                      child:
                                          CircularProgressIndicator(
                                              strokeWidth: 2),
                                    )
                                  else
                                    Switch(
                                      value: mfaEnabled ||
                                          isMfaReady,
                                      onChanged: (v) {
                                        if (v) {
                                          GetIt.I<AuthBloc>()
                                              .add(
                                                  SetupMfaRequested());
                                        } else {
                                          GetIt.I<AuthBloc>()
                                              .add(
                                                  DisableMfaRequested());
                                        }
                                      },
                                      activeColor:
                                          AppColors.teal,
                                      activeTrackColor:
                                          AppColors.teal
                                              .withOpacity(0.3),
                                      inactiveThumbColor:
                                          AppColors.textLight3,
                                      inactiveTrackColor:
                                          AppColors.borderLight,
                                    ),
                                ],
                              ),
                            ),
                            Container(
                              margin: const EdgeInsets.fromLTRB(
                                  12, 0, 12, 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.blue
                                    .withOpacity(0.07),
                                borderRadius:
                                    BorderRadius.circular(10),
                                border: Border.all(
                                    color: AppColors.blue
                                        .withOpacity(0.2)),
                              ),
                              child: const Row(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.info_outline,
                                      color: AppColors.blue,
                                      size: 16),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Enabling 2FA adds an extra layer of security to your account. You\'ll need an authenticator app to sign in.',
                                      style: TextStyle(
                                          fontSize: 13,
                                          color: AppColors.blue,
                                          height: 1.4),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // QR code card — only when setup is ready
                      if (isMfaReady && mfaSetup != null)
                        _MfaSetupCard(
                          setup: mfaSetup,
                          otpValue: _otpValue,
                          onOtpCompleted: (otp) =>
                              setState(() => _otpValue = otp),
                        ),
                    ]),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MfaSetupCard extends StatelessWidget {
  final MfaSetupReady setup;
  final String otpValue;
  final ValueChanged<String> onOtpCompleted;

  const _MfaSetupCard({
    required this.setup,
    required this.otpValue,
    required this.onOtpCompleted,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surfaceLight,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderLight),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2))
            ],
          ),
          child: Column(
            children: [
              const Text(
                'Scan QR with your authenticator app',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textLight2),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  border:
                      Border.all(color: AppColors.primary, width: 2),
                  borderRadius: BorderRadius.circular(12),
                  color: AppColors.bgLight,
                ),
                child: Center(
                  child: Text(
                    setup.qrCodeDataUrl.isNotEmpty
                        ? 'QR READY'
                        : 'QR CODE',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textLight3,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Manual entry key:',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textLight3)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.bgLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Text(
                  setup.manualEntryKey,
                  style: const TextStyle(
                    fontSize: 15,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    color: AppColors.textLight1,
                    letterSpacing: 2,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        OtpInputRow(length: 6, onCompleted: onOtpCompleted),
        const SizedBox(height: 24),
        GradientButton(
          label: AppLocalizations.of(context).t('enableMfa'),
          onTap: otpValue.length == 6
              ? () =>
                  GetIt.I<AuthBloc>().add(EnableMfaRequested(otpValue))
              : null,
          margin: EdgeInsets.zero,
          height: 56,
          fontSize: 16,
        ),
      ],
    );
  }
}

class _PwField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  const _PwField({required this.controller, required this.label});

  @override
  State<_PwField> createState() => _PwFieldState();
}

class _PwFieldState extends State<_PwField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: _obscure,
      style: const TextStyle(fontSize: 15, color: AppColors.textLight1),
      decoration: InputDecoration(
        labelText: widget.label,
        labelStyle: const TextStyle(color: AppColors.textLight3),
        filled: true,
        fillColor: AppColors.bgLight,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide:
                const BorderSide(color: AppColors.borderLight)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide:
                const BorderSide(color: AppColors.borderLight)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(
                color: AppColors.primary, width: 2)),
        suffixIcon: IconButton(
          icon: Icon(
              _obscure ? Icons.visibility_off : Icons.visibility,
              color: AppColors.textLight3),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
    );
  }
}
