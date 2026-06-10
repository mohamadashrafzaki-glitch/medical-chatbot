import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/error_parser.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../widgets/widgets.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _loading = false;
  bool _sent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? v) {
    final l10n = AppLocalizations.of(context);
    if (v == null || v.isEmpty) return l10n.t('emailRequired');
    if (!v.contains('@') || !v.contains('.')) return l10n.t('enterValidEmail');
    return null;
  }

  Future<void> _sendResetLink() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final repo = GetIt.I<AuthRepository>();
      await repo.forgotPassword(_emailController.text.trim());
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() { _sent = true; _loading = false; });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(l10n.t('resetLinkSent')),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
      Timer(const Duration(seconds: 2), () {
        if (mounted) context.go('/login');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(parseApiError(e)),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final topPad = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Gradient header ───────────────────────────────────────────
              Container(
                height: 180 + topPad,
                decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
                padding: EdgeInsets.fromLTRB(20, topPad + 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: () => context.go('/login'),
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
                    const Spacer(),
                    Text(
                      l10n.t('forgotPasswordTitle'),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ],
                ),
              ),
              // ── Content card ──────────────────────────────────────────────
              Container(
                color: AppColors.bgLight,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_sent) ...[
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          l10n.t('forgotPasswordInstruction'),
                          style: const TextStyle(fontSize: 15, color: AppColors.textLight3, height: 1.6),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              l10n.t('email'),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2),
                            ),
                          ),
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            validator: _validateEmail,
                            style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
                            decoration: InputDecoration(
                              hintText: 'your@email.com',
                              hintStyle: const TextStyle(fontSize: 16, color: AppColors.textLight3),
                              prefixIcon: const Icon(Icons.email_outlined, color: AppColors.textLight3),
                              filled: true,
                              fillColor: AppColors.surfaceLight,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.borderLight, width: 1.5),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.borderLight, width: 1.5),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.primary, width: 2),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
                              ),
                              focusedErrorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.danger, width: 2),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                              constraints: const BoxConstraints(minHeight: 56),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _loading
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
                              label: l10n.t('sendResetLink'),
                              onTap: _sendResetLink,
                              margin: EdgeInsets.zero,
                            ),
                    ] else ...[
                      // Success state
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.success, width: 1.5),
                        ),
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: AppColors.success.withOpacity(0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.check_circle_outline_rounded, color: AppColors.success, size: 36),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              l10n.t('checkYourEmail'),
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textLight1),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n.t('resetLinkSentLong').replaceAll('{email}', _emailController.text.trim()),
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 14, color: AppColors.textLight3, height: 1.6),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    GestureDetector(
                      onTap: () => context.go('/login'),
                      child: Center(
                        child: Text(
                          '← ${l10n.t('backToSignIn')}',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.primary),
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
      ),
    );
  }
}
