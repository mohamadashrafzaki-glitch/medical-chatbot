import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../blocs/auth/auth_bloc.dart';

// ── Brand tokens ──────────────────────────────────────────────────────────────
const Color _kTeal    = Color(0xFF00C9A7);
const Color _kBlue    = Color(0xFF1A7FFF);
const Color _kPrimary = Color(0xFF0D9488);
const Color _kText    = Color(0xFF111827);
const Color _kText2   = Color(0xFF374151);
const Color _kText3   = Color(0xFF6B7280);
const Color _kBorder  = Color(0xFFE2E8F0);
const Color _kSurface = Color(0xFFFFFFFF);
const Color _kError   = Color(0xFFDC2626);

const LinearGradient _kGrad = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [_kTeal, _kBlue],
);

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController    = TextEditingController();
  final _passwordController = TextEditingController();
  bool  _obscurePassword    = true;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: BlocListener<AuthBloc, AuthState>(
        listenWhen: (prev, curr) =>
            curr is Authenticated ||
            curr is AuthError ||
            curr is AuthLoading ||
            curr is EmailVerificationRequired ||
            curr is MfaRequired,
        listener: (context, state) {
          if (state is Authenticated) context.go('/');
          if (state is EmailVerificationRequired) {
            context.go('/verify-email', extra: state.email);
          }
          if (state is MfaRequired) {
            context.go('/mfa-verify', extra: {
              'mfaToken': state.mfaToken,
              'mfaPreference': state.mfaPreference,
            });
          }
          if (state is AuthError) {
            setState(() => _errorMessage = state.message);
          }
          if (state is AuthLoading) {
            setState(() => _errorMessage = null);
          }
        },
        child: Scaffold(
          backgroundColor: _kSurface,
          body: Column(
            children: [
              // ── Gradient header ──────────────────────────────────────────
              Container(
                decoration: const BoxDecoration(gradient: _kGrad),
                padding: const EdgeInsets.fromLTRB(20, 52, 20, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Logo row
                    Row(
                      children: [
                        _EkgIcon(size: 32),
                        const SizedBox(width: 8),
                        RichText(
                          text: const TextSpan(
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                              color: Colors.white,
                            ),
                            children: [
                              TextSpan(text: 'Medi'),
                              TextSpan(
                                text: 'Me',
                                style: TextStyle(color: Color(0xFFA5F3FC)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Welcome back',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Sign in to your account',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                        color: Colors.white.withOpacity(0.80),
                      ),
                    ),
                  ],
                ),
              ),

              // ── White card — slides up 20px over gradient ─────────────────
              Expanded(
                child: Transform.translate(
                  offset: const Offset(0, -20),
                  child: Container(
                    decoration: const BoxDecoration(
                      color: _kSurface,
                      borderRadius: BorderRadius.only(
                        topLeft:  Radius.circular(24),
                        topRight: Radius.circular(24),
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(0, 28, 0, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Email field
                          _FieldWrap(
                            label: 'Email address',
                            child: TextField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              style: const TextStyle(
                                fontSize: 16,
                                color: _kText,
                                fontFamily: 'Inter',
                              ),
                              decoration: _fieldDecoration('your@email.com'),
                            ),
                          ),

                          // Password field
                          _FieldWrap(
                            label: l.t('password'),
                            child: TextField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              style: const TextStyle(
                                fontSize: 16,
                                color: _kText,
                                fontFamily: 'Inter',
                              ),
                              decoration: _fieldDecoration('••••••••').copyWith(
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    size: 20,
                                    color: _kText3,
                                  ),
                                  onPressed: () => setState(
                                      () => _obscurePassword = !_obscurePassword),
                                ),
                              ),
                            ),
                          ),

                          // Forgot password — right-aligned
                          Padding(
                            padding: const EdgeInsets.only(right: 20, bottom: 16),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: GestureDetector(
                                onTap: () => context.go('/forgot-password'),
                                child: const Text(
                                  'Forgot password?',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: _kPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // Inline error banner
                          if (_errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: _kError.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: _kError.withOpacity(0.3)),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.error_outline,
                                        color: _kError, size: 18),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _errorMessage!,
                                        style: const TextStyle(
                                          color: _kError,
                                          fontSize: 13.5,
                                          height: 1.4,
                                          fontFamily: 'Inter',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                          // Sign In gradient button
                          BlocBuilder<AuthBloc, AuthState>(
                            buildWhen: (prev, curr) =>
                                curr is AuthLoading ||
                                curr is AuthError ||
                                curr is Authenticated ||
                                curr is Unauthenticated,
                            builder: (context, state) {
                              final isLoading = state is AuthLoading;
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 20),
                                child: SizedBox(
                                  height: 56,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: isLoading ? null : _kGrad,
                                      color: isLoading ? _kBorder : null,
                                      borderRadius:
                                          BorderRadius.circular(14),
                                    ),
                                    child: MaterialButton(
                                      onPressed: isLoading
                                          ? null
                                          : () {
                                              context.read<AuthBloc>().add(
                                                    LoginRequested(
                                                      _emailController.text
                                                          .trim(),
                                                      _passwordController.text,
                                                    ),
                                                  );
                                            },
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(14),
                                      ),
                                      child: isLoading
                                          ? const SizedBox(
                                              width: 24,
                                              height: 24,
                                              child:
                                                  CircularProgressIndicator(
                                                color: Colors.white,
                                                strokeWidth: 2.5,
                                              ),
                                            )
                                          : Text(
                                              l.t('signIn'),
                                              style: const TextStyle(
                                                fontFamily: 'Inter',
                                                fontSize: 18,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),

                          // OR divider
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 20),
                            child: Row(
                              children: [
                                const Expanded(
                                    child: Divider(
                                        color: _kBorder, thickness: 1)),
                                const Padding(
                                  padding:
                                      EdgeInsets.symmetric(horizontal: 10),
                                  child: Text(
                                    'or',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: _kText3,
                                    ),
                                  ),
                                ),
                                const Expanded(
                                    child: Divider(
                                        color: _kBorder, thickness: 1)),
                              ],
                            ),
                          ),

                          // Don't have an account?
                          const Text(
                            "Don't have an account?",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 15,
                              color: _kText3,
                            ),
                          ),
                          const SizedBox(height: 6),

                          // Create Account → (invite-only; links to sales)
                          GestureDetector(
                            onTap: () {
                              // Provider onboarding is invite-only.
                              // Contact sales@medime.dev for access.
                            },
                            child: const Text(
                              'Create Account →',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: _kPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 16,
        color: _kText3,
      ),
      filled: true,
      fillColor: _kSurface,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _kBorder, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _kBorder, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _kPrimary, width: 2),
      ),
    );
  }
}

// ── Field wrap with label ─────────────────────────────────────────────────────
class _FieldWrap extends StatelessWidget {
  final String label;
  final Widget child;
  const _FieldWrap({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: _kText2,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(height: 56, child: child),
        ],
      ),
    );
  }
}

// ── EKG icon ──────────────────────────────────────────────────────────────────
class _EkgIcon extends StatelessWidget {
  final double size;
  const _EkgIcon({this.size = 32});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.8,
      child: CustomPaint(painter: _EkgPainter()),
    );
  }
}

class _EkgPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = size.width * 0.07
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final double sx = size.width / 90;
    final double sy = size.height / 72;

    final path = Path();
    path.moveTo(8 * sx, 64 * sy);
    path.lineTo(8 * sx, 8 * sy);
    path.lineTo(30 * sx, 44 * sy);
    path.lineTo(35 * sx, 44 * sy);
    path.lineTo(38 * sx, 24 * sy);
    path.lineTo(44 * sx, 63 * sy);
    path.lineTo(49 * sx, 44 * sy);
    path.lineTo(54 * sx, 44 * sy);
    path.lineTo(82 * sx, 8 * sy);
    path.lineTo(82 * sx, 64 * sy);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_EkgPainter old) => false;
}
