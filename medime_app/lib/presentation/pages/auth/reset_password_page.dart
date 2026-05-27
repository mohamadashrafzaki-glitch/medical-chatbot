import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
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

  String _strengthLabel(int s) {
    switch (s) {
      case 0: return 'Too weak';
      case 1: return 'Weak';
      case 2: return 'Fair';
      case 3: return 'Good';
      case 4: return 'Strong password';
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
    if (_newPassController.text.isEmpty || _confirmController.text.isEmpty) {
      _showError('Please fill in all fields.');
      return;
    }
    if (!_matching) {
      _showError('Passwords do not match.');
      return;
    }
    if (_strength < 2) {
      _showError('Please choose a stronger password.');
      return;
    }
    setState(() => _loading = true);
    // TODO: wire to backend reset-password endpoint with token
    await Future.delayed(const Duration(seconds: 1));
    if (mounted) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Password reset successfully!'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      context.go('/login');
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
                  const Text(
                    'Set New Password',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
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
                    child: const Text(
                      'Your new password must be at least 8 characters and include an uppercase letter, a number, and a symbol for maximum security.',
                      style: TextStyle(fontSize: 15, color: AppColors.textLight3, height: 1.6),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // New Password field
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6),
                        child: Text(
                          'New Password',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2),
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
                      _strengthLabel(_strength),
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
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6),
                        child: Text(
                          'Confirm Password',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2),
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
                    const Row(
                      children: [
                        Icon(Icons.check_circle_rounded, color: AppColors.success, size: 16),
                        SizedBox(width: 4),
                        Text(
                          'Passwords match',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.success),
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
                          label: 'Reset Password',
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
