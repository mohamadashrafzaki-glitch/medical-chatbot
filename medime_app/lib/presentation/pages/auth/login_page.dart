import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/error_parser.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../widgets/widgets.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  // Shared instance — login writes tokens under the SAME options the rest of
  // the app reads them with (BUG-APP-REFRESH-STORAGE-001).
  final _storage = tokenStorage;
  bool _loading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      _showError('Please fill in all fields.');
      return;
    }
    setState(() => _loading = true);
    try {
      final repo = GetIt.I<AuthRepository>();
      final response = await repo.login(email, password);

      if (response.requiresEmailVerification == true) {
        if (mounted) context.go('/verify-email', extra: response.email ?? email);
        return;
      }

      if (response.requiresMfa == true) {
        if (mounted) {
          context.go('/mfa-verify', extra: {
            'mfaToken': response.mfaToken ?? '',
            'mfaPreference': response.mfaPreference ?? 'totp',
          });
        }
        return;
      }

      await _storage.write(key: 'access_token', value: response.accessToken);
      await _storage.write(key: 'refresh_token', value: response.refreshToken);

      if (mounted) {
        GetIt.I<AuthBloc>().add(CheckAuthStatus());
      }
    } catch (e) {
      if (mounted) _showError(parseApiError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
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
    // Router redirect (app_router.dart _RefreshStream) is the sole navigation
    // authority for Authenticated state. Having BlocListener also call
    // context.go('/') here caused double-navigation when LoginPage remained
    // in the animation stack during MFA verification, producing a grey page.
    return _buildBody(context);
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final topPad = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
              padding: EdgeInsets.fromLTRB(24, topPad + 52, 24, 56),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const EkgLogo(width: 30, height: 24),
                    const SizedBox(width: 8),
                    RichText(text: const TextSpan(
                      text: 'Medi',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                      children: [TextSpan(text: 'Me', style: TextStyle(color: Color(0xFFA5F3FC)))],
                    )),
                  ]),
                  const SizedBox(height: 20),
                  Text(
                    l10n.t('welcomeBack'),
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.t('signInToAccount'),
                    style: const TextStyle(fontSize: 15, color: Colors.white70),
                  ),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -20),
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
                      label: l10n.t('email'),
                      placeholder: 'your@email.com',
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    FieldBox(
                      label: l10n.t('password'),
                      placeholder: '••••••••',
                      obscure: true,
                      controller: _passwordController,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: GestureDetector(
                          onTap: () => context.go('/forgot-password'),
                          child: Text(
                            l10n.t('forgotPassword'),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _loading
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
                              label: l10n.t('signIn'),
                              onTap: _submit,
                              margin: EdgeInsets.zero,
                            ),
                    ),
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(children: [
                        const Expanded(child: Divider(color: AppColors.borderLight)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(l10n.t('or'), style: TextStyle(fontSize: 14, color: AppColors.textLight3)),
                        ),
                        const Expanded(child: Divider(color: AppColors.borderLight)),
                      ]),
                    ),
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${l10n.t('dontHaveAccount')} ',
                            style: const TextStyle(fontSize: 15, color: AppColors.textLight3),
                          ),
                          GestureDetector(
                            onTap: () => context.go('/register'),
                            child: Text(
                              '${l10n.t('createAccountTitle')} ${Directionality.of(context) == TextDirection.rtl ? '←' : '→'}',
                              style: const TextStyle(
                                fontSize: 15,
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
    );
  }
}
