import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/color_extensions.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../core/utils/error_handler.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});
  @override State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _emailC = TextEditingController();
  final _authRepo = getIt<AuthRepository>();

  bool _loading = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() { _emailC.dispose(); super.dispose(); }

  Future<void> _submit() async {
    final email = _emailC.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Please enter a valid email address.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      await _authRepo.forgotPassword(email);
      if (mounted) setState(() { _loading = false; _sent = true; });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = friendlyError(e, fallback: 'Something went wrong. Please try again.'); });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
              child: Column(children: [
                Text('MediMe', style: TextStyle(
                  fontSize: 40, fontWeight: FontWeight.w800,
                  color: AppColors.primary, letterSpacing: -1,
                )),
                const SizedBox(height: 4),
                Text('Reset your password', style: TextStyle(
                  fontSize: 16, color: context.appOnSurfaceMuted,
                )),
                const SizedBox(height: 40),

                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 20, offset: const Offset(0, 8))],
                  ),
                  child: _sent ? _SuccessView(email: _emailC.text.trim()) : _FormView(
                    emailC: _emailC,
                    loading: _loading,
                    error: _error,
                    onSubmit: _submit,
                  ),
                ),

                const SizedBox(height: 24),
                TextButton.icon(
                  onPressed: () => context.go('/login'),
                  icon: Icon(Icons.arrow_back, size: 18, color: AppColors.primary),
                  label: Text('Back to Sign In', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _FormView extends StatelessWidget {
  final TextEditingController emailC;
  final bool loading;
  final String? error;
  final VoidCallback onSubmit;
  const _FormView({required this.emailC, required this.loading, required this.error, required this.onSubmit});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Center(child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.lock_reset_outlined, size: 36, color: AppColors.primary),
      )),
      const SizedBox(height: 20),
      Center(child: Text('Forgot Password?', style: TextStyle(
        fontSize: 22, fontWeight: FontWeight.w700, color: context.appOnSurface,
      ))),
      const SizedBox(height: 8),
      Center(child: Text(
        'Enter your email address and we\'ll send you a link to reset your password.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, color: context.appOnSurfaceMuted, height: 1.5),
      )),
      const SizedBox(height: 28),

      Text('Email Address', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      const SizedBox(height: 8),
      TextField(
        controller: emailC,
        keyboardType: TextInputType.emailAddress,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: 'your@email.com',
          prefixIcon: Icon(Icons.email_outlined, size: 20),
        ),
      ),
      const SizedBox(height: 20),

      if (error != null)
        Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.error.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.error.withOpacity(0.3)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.error_outline, color: AppColors.error, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(error!, style: TextStyle(color: AppColors.error, fontSize: 13.5, height: 1.4))),
          ]),
        ),

      SizedBox(
        width: double.infinity, height: 52,
        child: ElevatedButton(
          onPressed: loading ? null : onSubmit,
          child: loading
              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Text('Send Reset Link', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
      ),
    ]);
  }
}

class _SuccessView extends StatelessWidget {
  final String email;
  const _SuccessView({required this.email});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF16A34A).withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.mark_email_read_outlined, size: 48, color: Color(0xFF16A34A)),
      ),
      const SizedBox(height: 24),
      const Text('Check Your Email', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      Text(
        'We sent a password reset link to\n$email',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, color: context.appOnSurfaceMuted, height: 1.6),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.primary.withOpacity(0.15)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline, size: 18, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(
            'The link expires in 1 hour. If you don\'t see the email, check your spam folder.',
            style: TextStyle(fontSize: 13, color: context.appOnSurfaceMuted, height: 1.5),
          )),
        ]),
      ),
      const SizedBox(height: 24),
      SizedBox(
        width: double.infinity, height: 48,
        child: ElevatedButton(
          onPressed: () => context.go('/login'),
          child: const Text('Back to Sign In', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      ),
    ]);
  }
}
