import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/color_extensions.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../blocs/auth/auth_bloc.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (prev, curr) =>
          curr is Authenticated || curr is AuthError || curr is AuthLoading ||
          curr is EmailVerificationRequired || curr is MfaRequired,
      listener: (context, state) {
        if (state is Authenticated) context.go('/');
        if (state is EmailVerificationRequired) {
          context.go('/verify-email', extra: state.email);
        }
        if (state is MfaRequired) {
          context.go('/mfa-verify', extra: {'mfaToken': state.mfaToken, 'mfaPreference': state.mfaPreference});
        }
        if (state is AuthError) {
          setState(() => _errorMessage = state.message);
        }
        if (state is AuthLoading) {
          setState(() => _errorMessage = null);
        }
      },
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0xFFE0F2FE), Color(0xFFF0F9FF), Colors.white],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    // Logo
                    Text('MediMe', style: TextStyle(
                      fontSize: 40, fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                      letterSpacing: -1,
                    )),
                    const SizedBox(height: 4),
                    Text(l.t('tagline'), style: TextStyle(
                      fontSize: 16, color: context.appOnSurfaceMuted,
                    )),
                    const SizedBox(height: 40),

                    // Card
                    Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 20, offset: const Offset(0, 8))],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(child: Text('Welcome Back', style: TextStyle(
                            fontSize: 24, fontWeight: FontWeight.w700, color: context.appOnSurface,
                          ))),
                          const SizedBox(height: 28),

                          Text(l.t('email'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                              hintText: 'your@email.com',
                              prefixIcon: const Icon(Icons.email_outlined, size: 20),
                            ),
                          ),
                          const SizedBox(height: 20),

                          Text(l.t('password'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              hintText: '••••••••',
                              prefixIcon: const Icon(Icons.lock_outline, size: 20),
                              suffixIcon: IconButton(
                                icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, size: 20),
                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(
                              onPressed: () => context.go('/forgot-password'),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 0),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text('Forgot password?', style: TextStyle(
                                color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w600,
                              )),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Inline error banner
                          if (_errorMessage != null)
                            Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: AppColors.error.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.error.withOpacity(0.3)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.error_outline, color: AppColors.error, size: 18),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _errorMessage!,
                                      style: TextStyle(color: AppColors.error, fontSize: 13.5, height: 1.4),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Sign In Button
                          BlocBuilder<AuthBloc, AuthState>(
                            buildWhen: (prev, curr) =>
                                curr is AuthLoading || curr is AuthError || curr is Authenticated || curr is Unauthenticated,
                            builder: (context, state) {
                              return SizedBox(
                                width: double.infinity,
                                height: 52,
                                child: ElevatedButton(
                                  onPressed: state is AuthLoading ? null : () {
                                    context.read<AuthBloc>().add(
                                      LoginRequested(_emailController.text.trim(), _passwordController.text),
                                    );
                                  },
                                  child: state is AuthLoading
                                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                      : Text(l.t('signIn'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                                ),
                              );
                            },
                          ),

                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(child: Text(l.t('dontHaveAccount'), style: TextStyle(color: context.appOnSurfaceMuted))),
                        TextButton(
                          onPressed: () => context.go('/register'),
                          child: Text(l.t('createAccount'), style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
