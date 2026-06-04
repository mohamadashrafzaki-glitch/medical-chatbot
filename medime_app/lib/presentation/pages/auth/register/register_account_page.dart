import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../widgets/widgets.dart';

class RegisterAccountPage extends StatefulWidget {
  const RegisterAccountPage({super.key});

  @override
  State<RegisterAccountPage> createState() => _RegisterAccountPageState();
}

class _RegisterAccountPageState extends State<RegisterAccountPage> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  int _passwordStrength = 0;

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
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

  String _strengthHint(int s, AppLocalizations l10n) {
    switch (s) {
      case 0: return l10n.t('passwordVeryWeak');
      case 1: return l10n.t('passwordWeak');
      case 2: return l10n.t('passwordFair');
      case 3: return l10n.t('passwordGood');
      case 4: return l10n.t('passwordStrong');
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

  String? _validateEmail(String? v) {
    if (v == null || v.isEmpty) return 'Email is required';
    if (!v.contains('@') || !v.contains('.')) return 'Enter a valid email';
    return null;
  }

  String? _validatePassword(String? v) {
    if (v == null || v.isEmpty) return 'Password is required';
    if (v.length < 8) return 'At least 8 characters';
    if (!v.contains(RegExp(r'[0-9]'))) return 'Must contain a number';
    return null;
  }

  String? _validateRequired(String? v, String field) {
    if (v == null || v.trim().isEmpty) return '$field is required';
    if (v.trim().length < 2) return '$field is too short';
    return null;
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) return;
    context.go('/register/identity', extra: {
      'email': _emailController.text.trim(),
      'password': _passwordController.text,
      'role': 'patient',
      'firstName': _firstNameController.text.trim(),
      'lastName': _lastNameController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final topPad = MediaQuery.of(context).padding.top;
    final strengthColor = _strengthColor(_passwordStrength);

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
                decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
                padding: EdgeInsets.fromLTRB(20, topPad + 16, 20, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: () => context.go('/login'),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.arrow_back_rounded, color: Colors.white70, size: 16),
                          SizedBox(width: 4),
                          Text(
                            l10n.t('backToSignIn'),
                            style: TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.t('createAccountTitle'),
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.t('freeTagline'),
                      style: TextStyle(fontSize: 15, color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Text(
                          l10n.t('step1of4'),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '· ${l10n.t('accountSetup')}',
                          style: const TextStyle(fontSize: 13, color: Colors.white70),
                        ),
                      ],
                    ),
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
              // ── White card ────────────────────────────────────────────────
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
                      FieldBox(
                        label: l10n.t('firstName'),
                        placeholder: 'John',
                        controller: _firstNameController,
                        validator: (v) => _validateRequired(v, 'First name'),
                      ),
                      FieldBox(
                        label: l10n.t('lastName'),
                        placeholder: 'Doe',
                        controller: _lastNameController,
                        validator: (v) => _validateRequired(v, 'Last name'),
                      ),
                      FieldBox(
                        label: l10n.t('email'),
                        placeholder: 'your@email.com',
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        validator: _validateEmail,
                      ),
                      FieldBox(
                        label: l10n.t('password'),
                        placeholder: '••••••••',
                        obscure: true,
                        controller: _passwordController,
                        onChanged: (v) => setState(() => _passwordStrength = _calcStrength(v)),
                        validator: _validatePassword,
                      ),
                      // Password strength bar
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                        child: Row(
                          children: List.generate(4, (i) {
                            final filled = i < _passwordStrength;
                            return Expanded(
                              child: Container(
                                height: 5,
                                margin: EdgeInsetsDirectional.only(end: i < 3 ? 4 : 0),
                                decoration: BoxDecoration(
                                  color: filled ? strengthColor : AppColors.borderLight,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      if (_passwordStrength > 0)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                          child: Text(
                            _strengthHint(_passwordStrength, l10n),
                            style: TextStyle(fontSize: 12, color: strengthColor, fontWeight: FontWeight.w500),
                          ),
                        )
                      else
                        const SizedBox(height: 8),
                      FieldBox(
                        label: l10n.t('confirmPassword'),
                        placeholder: '••••••••',
                        obscure: true,
                        controller: _confirmController,
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Please confirm your password';
                          if (v != _passwordController.text) return 'Passwords do not match';
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: GradientButton(
                          label: l10n.t('continueBtn'),
                          onTap: _continue,
                          margin: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                          l10n.t('termsPrivacy'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12, color: AppColors.textLight3),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${l10n.t('alreadyHaveAccount')} ',
                              style: const TextStyle(fontSize: 14, color: AppColors.textLight3),
                            ),
                            GestureDetector(
                              onTap: () => context.go('/login'),
                              child: Text(
                                l10n.t('signIn'),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
