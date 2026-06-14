import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/error_parser.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../widgets/widgets.dart';

class ResetPasswordPage extends StatefulWidget {
  final String token;

  const ResetPasswordPage({super.key, required this.token});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _newPassController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _loading = false;
  int _strength = 0; // 0-4

  @override
  void dispose() {
    _newPassController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  int _calcStrength(String pw) {
    int score = 0;
    if (pw.length >= 8) score++;
    if (pw.contains(RegExp(r'[A-Z]'))) score++;
    if (pw.contains(RegExp(r'[0-9]'))) score++;
    if (pw.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) score++;
    return score;
  }

  String _strengthLabel(int s, AppLocalizations l10n) {
    switch (s) {
      case 0: return l10n.t('passwordTooWeak');
      case 1: return l10n.t('passwordWeak2');
      case 2: return l10n.t('passwordFair2');
      case 3: return l10n.t('passwordGood2');
      case 4: return l10n.t('passwordStrong2');
      default: return '';
    }
  }

  Color _strengthColor(int s) {
    switch (s) {
      case 0:
      case 1: return AppColors.danger;
      case 2: return AppColors.warning;
      case 3: return const Color(0xFF84CC16);
      case 4: return AppColors.success;
      default: return AppColors.borderLight;
    }
  }

  bool get _matching =>
      _confirmController.text.isNotEmpty &&
      _newPassController.text == _confirmController.text;

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (_newPassController.text.isEmpty || _confirmController.text.isEmpty) {
      _showError(l10n.t('fillAllFields'));
      return;
    }
    if (!_matching) {
      _showError(l10n.t('passwordsDoNotMatch'));
      return;
    }
    if (_strength < 2) {
      _showError(l10n.t('chooseStrongerPassword'));
      return;
    }
    setState(() => _loading = true);
    try {
      await GetIt.I<AuthRepository>().resetPassword(
        token: widget.token,
        newPassword: _newPassController.text,
      );
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.t('passwordReset')),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      context.go('/login');
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showError(parseApiError(e));
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final topPad = MediaQuery.of(context).padding.top;
    final strengthColor = _strengthColor(_strength);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: SingleChildScrollView(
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
                    l10n.t('newPasswordTitle'),
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ],
              ),
            ),
            // ── Content ───────────────────────────────────────────────────
            Container(
              color: AppColors.bgLight,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Instruction card
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l10n.t('passwordRequirements'),
                      style: const TextStyle(fontSize: 15, color: AppColors.textLight3, height: 1.6),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // New Password field
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          l10n.t('newPassword'),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2),
                        ),
                      ),
                      _PasswordField(
                        controller: _newPassController,
                        placeholder: '••••••••',
                        onChanged: (v) => setState(() => _strength = _calcStrength(v)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Strength indicator
                  Row(
                    children: List.generate(4, (i) {
                      final filled = i < _strength;
                      return Expanded(
                        child: Container(
                          height: 6,
                          margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
                          decoration: BoxDecoration(
                            color: filled ? strengthColor : AppColors.borderLight,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      );
                    }),
                  ),
                  if (_strength > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      _strengthLabel(_strength, l10n),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: strengthColor,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  // Confirm Password field
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          l10n.t('confirmPassword'),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2),
                        ),
                      ),
                      _PasswordField(
                        controller: _confirmController,
                        placeholder: '••••••••',
                        onChanged: (_) => setState(() {}),
                        successBorder: _matching,
                      ),
                    ],
                  ),
                  if (_matching) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          l10n.t('passwordsMatch'),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.success),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 28),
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
                          label: l10n.t('resetPassword'),
                          onTap: _submit,
                          margin: EdgeInsets.zero,
                        ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String placeholder;
  final ValueChanged<String>? onChanged;
  final bool successBorder;

  const _PasswordField({
    required this.controller,
    required this.placeholder,
    this.onChanged,
    this.successBorder = false,
  });

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscure,
      onChanged: widget.onChanged,
      style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
      decoration: InputDecoration(
        hintText: widget.placeholder,
        hintStyle: const TextStyle(fontSize: 16, color: AppColors.textLight3),
        suffixIcon: IconButton(
          icon: Icon(
            _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            color: AppColors.textLight3,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
        filled: true,
        fillColor: AppColors.surfaceLight,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderLight, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: widget.successBorder ? AppColors.success : AppColors.borderLight,
            width: widget.successBorder ? 2 : 1.5,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: widget.successBorder ? AppColors.success : AppColors.primary,
            width: 2,
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
        constraints: const BoxConstraints(minHeight: 56),
      ),
    );
  }
}
