import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../widgets/widgets.dart';

class MfaSetupPage extends StatefulWidget {
  const MfaSetupPage({super.key});

  @override
  State<MfaSetupPage> createState() => _MfaSetupPageState();
}

class _MfaSetupPageState extends State<MfaSetupPage> {
  String _otpCode = '';

  @override
  void initState() {
    super.initState();
    final auth = GetIt.I<AuthBloc>().state;
    final alreadyEnabled = auth is Authenticated && (auth.user.mfaEnabled ?? false);
    if (!alreadyEnabled) {
      GetIt.I<AuthBloc>().add(SetupMfaRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;

    return BlocConsumer<AuthBloc, AuthState>(
      bloc: GetIt.I<AuthBloc>(),
      listenWhen: (_, s) =>
          s is MfaEnabled || s is MfaDisabled || s is AuthError,
      listener: (ctx, state) {
        if (state is MfaEnabled) {
          ScaffoldMessenger.of(ctx).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(ctx).t('twoFactorAuth'))),
          );
          ctx.pop();
        } else if (state is MfaDisabled) {
          ScaffoldMessenger.of(ctx).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(ctx).t('twoFactorAuth'))),
          );
          ctx.pop();
        } else if (state is AuthError) {
          ScaffoldMessenger.of(ctx).showSnackBar(
            SnackBar(content: Text(state.message)),
          );
        }
      },
      builder: (context, state) {
        final l10n = AppLocalizations.of(context);
        final isLoading = state is AuthLoading;
        final setupReady = state is MfaSetupReady ? state : null;

        final authState = GetIt.I<AuthBloc>().state;
        final email = authState is Authenticated ? (authState.user.email ?? '') : '';
        final mfaEnabled = authState is Authenticated ? (authState.user.mfaEnabled ?? false) : false;

        return Scaffold(
          backgroundColor: AppColors.bgLight,
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Container(
                  decoration:
                      const BoxDecoration(gradient: AppColors.gradientPrimary),
                  padding: EdgeInsets.fromLTRB(20, topPad + 16, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () => context.pop(),
                        child: Row(children: [
                          const Icon(Icons.arrow_back_ios,
                              color: Colors.white, size: 18),
                          const SizedBox(width: 4),
                          Text(l10n.t('back'),
                              style: const TextStyle(color: Colors.white, fontSize: 14)),
                        ]),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l10n.t('twoFactorAuth'),
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Secure your account with an authenticator app',
                        style: TextStyle(fontSize: 14, color: Color(0xCCFFFFFF)),
                      ),
                    ],
                  ),
                ),
              ),
              if (isLoading)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (mfaEnabled)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.success.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.success.withOpacity(0.3)),
                        ),
                        child: Row(children: [
                          Icon(Icons.verified_user_rounded, color: AppColors.success, size: 20),
                          SizedBox(width: 10),
                          Expanded(child: Text(
                            l10n.t('twoFactorAuth'),
                            style: TextStyle(fontSize: 14, color: AppColors.textLight1, height: 1.4),
                          )),
                        ]),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.danger,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => GetIt.I<AuthBloc>().add(DisableMfaRequested()),
                          child: Text(l10n.t('twoFactorAuth'),
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ]),
                  ),
                )
              else if (setupReady != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _StepCard(
                        step: '1',
                        title: 'Scan with authenticator app',
                        child: _QrSection(
                          manualKey: setupReady.manualEntryKey,
                          email: email,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _StepCard(
                        step: '2',
                        title: 'Enter the 6-digit code',
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: OtpInputRow(
                            length: 6,
                            onCompleted: (otp) =>
                                setState(() => _otpCode = otp),
                            onChanged: (otp) =>
                                setState(() => _otpCode = otp),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      GradientButton(
                        label: isLoading ? 'Verifying…' : l10n.t('twoFactorAuth'),
                        margin: EdgeInsets.zero,
                        height: 56,
                        fontSize: 16,
                        onTap: _otpCode.length == 6 && !isLoading
                            ? () => GetIt.I<AuthBloc>()
                                .add(EnableMfaRequested(_otpCode))
                            : null,
                      ),
                    ]),
                  ),
                )
              else
                const SliverFillRemaining(
                  child: Center(
                    child: Text(
                      'Loading setup…',
                      style: TextStyle(color: AppColors.textLight3),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StepCard extends StatelessWidget {
  final String step;
  final String title;
  final Widget child;

  const _StepCard({
    required this.step,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    step,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textLight1),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _QrSection extends StatelessWidget {
  final String manualKey;
  final String email;

  const _QrSection({required this.manualKey, required this.email});

  String get _otpUri =>
      'otpauth://totp/MediMe:$email?secret=$manualKey&issuer=MediMe';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primary, width: 2),
            ),
            child: QrImageView(
              data: _otpUri,
              version: QrVersions.auto,
              size: 180,
              backgroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Or enter this key manually:',
          style: TextStyle(fontSize: 12, color: AppColors.textLight3),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () {
            Clipboard.setData(ClipboardData(text: manualKey));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Key copied to clipboard')),
            );
          },
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.bgLight,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  manualKey,
                  style: const TextStyle(
                    fontSize: 14,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    color: AppColors.textLight1,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.copy_outlined,
                    size: 16, color: AppColors.textLight3),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
