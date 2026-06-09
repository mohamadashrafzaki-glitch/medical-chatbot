import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/error_parser.dart';
import '../../../data/models/user_profile_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../widgets/widgets.dart';

/// Shown to a NEW device after MFA succeeds but an existing device must approve
/// the sign-in. Self-contained: polls `GET /auth/login-approval/:id` every few
/// seconds with a 2-minute countdown. On `approved` it hands the returned
/// tokens to [AuthBloc] (reusing the normal auth-success path) and the router
/// redirect carries the user to the dashboard. On `denied`/`expired` it shows
/// a friendly error with a button back to `/login`.
class LoginApprovalWaitingPage extends StatefulWidget {
  final String approvalId;

  const LoginApprovalWaitingPage({super.key, required this.approvalId});

  @override
  State<LoginApprovalWaitingPage> createState() =>
      _LoginApprovalWaitingPageState();
}

class _LoginApprovalWaitingPageState extends State<LoginApprovalWaitingPage> {
  static const _pollInterval = Duration(seconds: 3);
  static const _totalSeconds = 120; // 2-minute approval window

  Timer? _pollTimer;
  Timer? _countdownTimer;
  int _secondsLeft = _totalSeconds;
  bool _polling = false;
  bool _finished = false; // stop after a terminal outcome
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _startCountdown();
    _startPolling();
  }

  void _startCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() {
        if (_secondsLeft > 0) {
          _secondsLeft--;
        } else {
          t.cancel();
        }
      });
    });
  }

  void _startPolling() {
    // Poll once immediately, then on an interval.
    _poll();
    _pollTimer = Timer.periodic(_pollInterval, (_) => _poll());
  }

  Future<void> _poll() async {
    if (_polling || _finished || !mounted) return;
    _polling = true;
    try {
      final res =
          await GetIt.I<AuthRepository>().pollLoginApproval(widget.approvalId);
      final status = res['status'] as String?;
      if (!mounted) return;
      switch (status) {
        case 'approved':
          _onApproved(res);
          break;
        case 'denied':
          _onTerminal(AppLocalizations.of(context).t('loginDenied'));
          break;
        case 'expired':
          _onTerminal(AppLocalizations.of(context).t('loginExpired'));
          break;
        default:
          // 'pending' — keep waiting.
          break;
      }
    } catch (e) {
      // Transient network errors are non-fatal; keep polling until the
      // countdown expires.
      if (mounted && _secondsLeft <= 0 && !_finished) {
        _onTerminal(parseApiError(e));
      }
    } finally {
      _polling = false;
    }
  }

  void _onApproved(Map<String, dynamic> res) {
    _stopTimers();
    setState(() => _finished = true);
    final user = UserProfileDto.fromJson(
        Map<String, dynamic>.from(res['user'] as Map));
    GetIt.I<AuthBloc>().add(LoginApprovalGranted(
      accessToken: res['accessToken'] as String? ?? '',
      refreshToken: res['refreshToken'] as String? ?? '',
      user: user,
    ));
    // Router redirect (_RefreshStream) navigates to '/' on Authenticated.
  }

  void _onTerminal(String message) {
    _stopTimers();
    setState(() {
      _finished = true;
      _errorMessage = message;
    });
  }

  void _stopTimers() {
    _pollTimer?.cancel();
    _countdownTimer?.cancel();
  }

  @override
  void dispose() {
    _stopTimers();
    super.dispose();
  }

  String get _countdownLabel {
    final m = _secondsLeft ~/ 60;
    final s = _secondsLeft % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Gradient header ────────────────────────────────────────────
            Container(
              decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
              padding: EdgeInsets.fromLTRB(24, topPad + 32, 24, 36),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _errorMessage != null
                          ? Icons.gpp_bad_outlined
                          : Icons.devices_outlined,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.t('approveSignInTitle'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ],
              ),
            ),
            // ── Content ────────────────────────────────────────────────────
            Container(
              color: AppColors.bgLight,
              padding: const EdgeInsets.all(24),
              child: _errorMessage != null
                  ? _buildError(l10n)
                  : _buildWaiting(l10n),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWaiting(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        const Center(
          child: SizedBox(
            width: 48,
            height: 48,
            child: CircularProgressIndicator(
              color: AppColors.primary,
              strokeWidth: 3,
            ),
          ),
        ),
        const SizedBox(height: 28),
        Text(
          l10n.t('approveSignInBody'),
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 15, color: AppColors.textLight1, height: 1.55),
        ),
        const SizedBox(height: 24),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceLight,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderLight),
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.timer_outlined, color: AppColors.primary, size: 18),
              const SizedBox(width: 8),
              Text(
                '${l10n.t('expiresIn')} $_countdownLabel',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textLight1,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Center(
          child: GestureDetector(
            onTap: () => context.go('/login'),
            child: Text(
              l10n.t('cancelSignIn'),
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary),
            ),
          ),
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildError(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text(
          _errorMessage ?? '',
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 15, color: AppColors.danger, height: 1.55, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 28),
        GradientButton(
          label: l10n.t('backToSignIn'),
          onTap: () => context.go('/login'),
          margin: EdgeInsets.zero,
        ),
        const SizedBox(height: 40),
      ],
    );
  }
}
