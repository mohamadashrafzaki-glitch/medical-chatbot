import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../blocs/auth/auth_bloc.dart';
import '../../../widgets/widgets.dart';

class VerifyEmailPage extends StatefulWidget {
  final String email;
  final Map<String, dynamic> registrationData;

  const VerifyEmailPage({
    super.key,
    required this.email,
    required this.registrationData,
  });

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  String _otp = '';
  int _resendSeconds = 47;
  int _codeExpiresSeconds = 11 * 60 + 23;
  int _attemptsUsed = 0;
  int _otpResetKey = 0; // increment to force OtpInputRow rebuild (clears fields)
  Timer? _resendTimer;
  Timer? _expiryTimer;

  @override
  void initState() {
    super.initState();
    _startResendTimer();
    _startExpiryTimer();
  }

  void _startResendTimer() {
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() {
        if (_resendSeconds > 0) _resendSeconds--; else t.cancel();
      });
    });
  }

  void _startExpiryTimer() {
    _expiryTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() {
        if (_codeExpiresSeconds > 0) _codeExpiresSeconds--; else t.cancel();
      });
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _expiryTimer?.cancel();
    super.dispose();
  }

  String _fmt(int sec) {
    final m = sec ~/ 60;
    final s = sec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  void _verify(String code) {
    if (code.length < 6) return;
    setState(() => _attemptsUsed++);
    GetIt.I<AuthBloc>().add(VerifyEmailRequested(widget.email, code));
  }

  void _resend() {
    GetIt.I<AuthBloc>().add(ResendVerificationRequested(widget.email));
    setState(() {
      _resendSeconds = 60;
      _attemptsUsed = 0;
      _codeExpiresSeconds = 11 * 60 + 23;
      _otp = '';
      _otpResetKey++;
    });
    _resendTimer?.cancel();
    _expiryTimer?.cancel();
    _startResendTimer();
    _startExpiryTimer();
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final showWarning = _attemptsUsed >= 3;

    return BlocListener<AuthBloc, AuthState>(
      bloc: GetIt.I<AuthBloc>(),
      listener: (context, state) {
        if (state is Authenticated) {
          context.go('/register/complete', extra: {
            'firstName': (widget.registrationData['firstName'] as String?) ?? 'there',
          });
        } else if (state is AuthError) {
          setState(() { _otp = ''; _otpResetKey++; });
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
          final l10n = AppLocalizations.of(context);
          final loading = state is AuthLoading;
          return Scaffold(
            backgroundColor: AppColors.bgLight,
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Gradient header ───────────────────────────────────────
                  Container(
                    decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
                    padding: EdgeInsets.fromLTRB(20, topPad + 16, 20, 36),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: () => context.go('/register'),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.t('verifyYourEmail'),
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${l10n.t('codeSentTo')} ${widget.email}',
                          style: const TextStyle(fontSize: 14, color: Colors.white70),
                        ),
                        const SizedBox(height: 16),
                        Row(children: [
                          Text(l10n.t('step1of4'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
                          const SizedBox(width: 8),
                          Text('· ${l10n.t('verifyEmail')}', style: const TextStyle(fontSize: 13, color: Colors.white70)),
                        ]),
                        const SizedBox(height: 10),
                        Row(
                          children: List.generate(4, (i) => Expanded(
                            child: Container(
                              height: 4,
                              margin: EdgeInsetsDirectional.only(end: i < 3 ? 4 : 0),
                              decoration: BoxDecoration(
                                color: i == 0 ? Colors.white : Colors.white.withOpacity(0.35),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          )),
                        ),
                      ],
                    ),
                  ),
                  // ── Content card ──────────────────────────────────────────
                  Transform.translate(
                    offset: const Offset(0, -16),
                    child: Container(
                      decoration: const BoxDecoration(
                        color: AppColors.surfaceLight,
                        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 28),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                            child: Text(
                              l10n.t('enterOtpPrompt'),
                              style: const TextStyle(fontSize: 15, color: AppColors.textLight3, height: 1.6),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: OtpInputRow(
                              key: ValueKey(_otpResetKey),
                              length: 6,
                              onCompleted: (v) {
                                setState(() => _otp = v);
                                _verify(v);
                              },
                              onChanged: (v) => setState(() => _otp = v),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: loading
                                ? Container(
                                    height: 56,
                                    decoration: BoxDecoration(
                                      gradient: _otp.length == 6 ? AppColors.gradientPrimary : null,
                                      color: _otp.length < 6 ? AppColors.borderLight : null,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Center(
                                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                    ),
                                  )
                                : GradientButton(
                                    label: l10n.t('verifyCode'),
                                    onTap: _otp.length == 6 ? () => _verify(_otp) : null,
                                    margin: EdgeInsets.zero,
                                  ),
                          ),
                          const SizedBox(height: 16),
                          Center(
                            child: _resendSeconds > 0
                                ? Text(
                                    '${l10n.t('didntReceiveResendIn')} ${_fmt(_resendSeconds)}',
                                    style: const TextStyle(fontSize: 14, color: AppColors.textLight3),
                                  )
                                : GestureDetector(
                                    onTap: _resend,
                                    child: Text(
                                      l10n.t('didntReceiveResend'),
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                          ),
                          if (showWarning) ...[
                            const SizedBox(height: 16),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFFBEB),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.warning, width: 1.5),
                                ),
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 18),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        '$_attemptsUsed of 5 attempts used. Code expires in ${_fmt(_codeExpiresSeconds)}.',
                                        style: const TextStyle(fontSize: 13, color: Color(0xFF92400E), height: 1.5),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 40),
                        ],
                      ),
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
