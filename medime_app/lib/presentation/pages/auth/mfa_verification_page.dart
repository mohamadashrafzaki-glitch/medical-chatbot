import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../widgets/widgets.dart';

class MfaVerificationPage extends StatefulWidget {
  final String mfaToken;
  final String mfaPreference;

  const MfaVerificationPage({
    super.key,
    required this.mfaToken,
    required this.mfaPreference,
  });

  @override
  State<MfaVerificationPage> createState() => _MfaVerificationPageState();
}

class _MfaVerificationPageState extends State<MfaVerificationPage> {
  String _otpValue = '';
  int _secondsLeft = 300;
  int _otpResetKey = 0; // increment to force OtpInputRow rebuild on error
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() {
        if (_secondsLeft > 0) _secondsLeft--; else t.cancel();
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _countdownLabel {
    final m = _secondsLeft ~/ 60;
    final s = _secondsLeft % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String _instructionText(AppLocalizations l10n) => widget.mfaPreference == 'totp'
      ? l10n.t('enterAuthCode')
      : l10n.t('enterSmsCode');

  void _submit(String code) {
    if (code.length < 6) return;
    GetIt.I<AuthBloc>().add(MfaVerifyRequested(widget.mfaToken, code));
  }

  void _resend() {
    setState(() { _secondsLeft = 300; _otpValue = ''; _otpResetKey++; });
    _timer?.cancel();
    _startTimer();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(AppLocalizations.of(context).t('newCodeSent')),
      backgroundColor: AppColors.primary,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final l10n = AppLocalizations.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return BlocListener<AuthBloc, AuthState>(
      bloc: GetIt.I<AuthBloc>(),
      listener: (context, state) {
        if (state is LoginApprovalRequired) {
          context.go('/login-approval', extra: state.approvalId);
          return;
        }
        if (state is AuthError) {
          setState(() { _otpValue = ''; _otpResetKey++; });
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(state.message),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ));
        }
      },
      child: BlocBuilder<AuthBloc, AuthState>(
        bloc: GetIt.I<AuthBloc>(),
        builder: (context, state) {
          final loading = state is AuthLoading;
          return Scaffold(
            backgroundColor: AppColors.bgLight,
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Full gradient header ──────────────────────────────────
                  Container(
                    decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
                    padding: EdgeInsets.fromLTRB(24, topPad + 32, 24, 36),
                    child: Column(
                      children: [
                        // Shield icon circle
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.shield_outlined,
                            color: Colors.white,
                            size: 36,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.t('twoFactorAuthTitle'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _instructionText(l10n),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 15, color: Color(0xD9FFFFFF)),
                        ),
                      ],
                    ),
                  ),
                  // ── Content ───────────────────────────────────────────────
                  Container(
                    color: AppColors.bgLight,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),
                        OtpInputRow(
                          key: ValueKey(_otpResetKey),
                          length: 6,
                          onCompleted: (v) {
                            setState(() => _otpValue = v);
                            _submit(v);
                          },
                          onChanged: (v) => setState(() => _otpValue = v),
                        ),
                        const SizedBox(height: 24),
                        // Info card
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.surfaceLight,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${l10n.t('codeExpiresIn')} $_countdownLabel',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textLight1,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                widget.mfaPreference == 'totp'
                                    ? l10n.t('openAuthApp')
                                    : l10n.t('checkPhoneSms'),
                                style: const TextStyle(fontSize: 13, color: AppColors.textLight3, height: 1.55),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        loading
                            ? Container(
                                height: 56,
                                decoration: BoxDecoration(
                                  gradient: AppColors.gradientPrimary,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Center(
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                ),
                              )
                            : GradientButton(
                                label: l10n.t('verifyCode'),
                                onTap: _otpValue.length == 6 ? () => _submit(_otpValue) : null,
                                margin: EdgeInsets.zero,
                              ),
                        const SizedBox(height: 20),
                        Center(
                          child: _secondsLeft > 0
                              ? Text(
                                  '${l10n.t('didntReceiveCode')} $_countdownLabel',
                                  style: const TextStyle(fontSize: 14, color: AppColors.textLight3),
                                )
                              : GestureDetector(
                                  onTap: _resend,
                                  child: Text(
                                    '${l10n.t('didntReceiveCode')} ${l10n.t('resend')}',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                        ),
                        const SizedBox(height: 20),
                        Center(
                          child: GestureDetector(
                            onTap: () => context.go('/login'),
                            child: Text(
                              '${isRtl ? '→' : '←'} ${l10n.t('backToSignIn')}',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary),
                            ),
                          ),
                        ),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
