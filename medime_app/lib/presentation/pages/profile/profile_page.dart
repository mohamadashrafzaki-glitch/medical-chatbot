import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/user_profile_dto.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../widgets/widgets.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  void _showLogoutDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Log Out',
            style: TextStyle(fontWeight: FontWeight.w800)),
        content: const Text(
          'Are you sure you want to log out of MediMe?',
          style: TextStyle(
              fontSize: 14, color: AppColors.textLight2, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.textLight3)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              GetIt.I<AuthBloc>().add(LogoutRequested());
            },
            child: const Text('Log Out',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      bloc: GetIt.I<AuthBloc>(),
      listener: (ctx, state) {
        if (state is Unauthenticated) context.go('/login');
      },
      child: BlocBuilder<AuthBloc, AuthState>(
        bloc: GetIt.I<AuthBloc>(),
        builder: (context, authState) {
          final user =
              authState is Authenticated ? authState.user : null;
          return Scaffold(
            backgroundColor: AppColors.bgLight,
            body: Column(
              children: [
                _ProfileHeader(user: user),
                Expanded(
                  child: ListView(
                    padding:
                        const EdgeInsets.fromLTRB(16, 20, 16, 40),
                    children: [
                      _SectionLabel('Account'),
                      AppCard(
                        margin: const EdgeInsets.only(bottom: 20),
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            _ProfileListTile(
                              emoji: '👤',
                              title: 'Personal Information',
                              onTap: () => context.push('/personal-info'),
                              showDivider: true,
                            ),
                            _ProfileListTile(
                              emoji: '🛡️',
                              title: 'Two-Factor Auth',
                              onTap: () => context.push('/mfa-setup'),
                              showDivider: true,
                            ),
                            _ProfileListTile(
                              emoji: '🔒',
                              title: 'Change Password',
                              onTap: () =>
                                  context.go('/security-settings'),
                              showDivider: false,
                            ),
                          ],
                        ),
                      ),
                      _SectionLabel('Health'),
                      AppCard(
                        margin: const EdgeInsets.only(bottom: 20),
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            _ProfileListTile(
                              emoji: '🏥',
                              title: 'Insurance Details',
                              onTap: () => context.push('/insurance'),
                              showDivider: true,
                            ),
                            _ProfileListTile(
                              emoji: '🚨',
                              title: 'Emergency Contacts',
                              onTap: () => context.push('/emergency-contacts'),
                              showDivider: false,
                            ),
                          ],
                        ),
                      ),
                      _SectionLabel('App'),
                      AppCard(
                        margin: const EdgeInsets.only(bottom: 20),
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            _ProfileListTile(
                              emoji: '🔔',
                              title: 'Notifications',
                              onTap: () =>
                                  context.go('/notifications'),
                              showDivider: true,
                            ),
                            _ProfileListTileWithTrailing(
                              emoji: '🌐',
                              title: 'Language',
                              trailing: 'English',
                              onTap: () => context.go('/settings'),
                              showDivider: false,
                            ),
                          ],
                        ),
                      ),
                      AppCard(
                        variant: AppCardVariant.danger,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding:
                            const EdgeInsets.symmetric(vertical: 16),
                        onTap: () => _showLogoutDialog(context),
                        child: const Center(
                          child: Text(
                            'Log Out',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.danger,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Center(
                        child: Text(
                          'MediMe · v2.1.0',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textLight3),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── Profile gradient header ───────────────────────────────────────────────────
class _ProfileHeader extends StatelessWidget {
  final UserProfileDto? user;
  const _ProfileHeader({this.user});

  @override
  Widget build(BuildContext context) {
    final firstName = user?.firstName ?? '';
    final lastName = user?.lastName ?? '';
    final displayName =
        (firstName.isNotEmpty || lastName.isNotEmpty)
            ? '$firstName $lastName'.trim()
            : 'My Profile';
    final role = user?.role ?? 'patient';
    final id = user?.id ?? '';
    final subtitle = id.isNotEmpty
        ? '${role[0].toUpperCase()}${role.substring(1)} · ID: $id'
        : '${role[0].toUpperCase()}${role.substring(1)}';

    return Container(
      decoration:
          const BoxDecoration(gradient: AppColors.gradientPrimary),
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 20,
        20,
        28,
      ),
      child: Center(
        child: Column(
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Center(
                child: Text('👤',
                    style: TextStyle(fontSize: 36)),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              displayName,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                  fontSize: 14, color: Color(0xCCFFFFFF)),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Section label ─────────────────────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppColors.textLight1,
        ),
      ),
    );
  }
}

// ── Profile list tile ─────────────────────────────────────────────────────────
class _ProfileListTile extends StatelessWidget {
  final String emoji;
  final String title;
  final VoidCallback onTap;
  final bool showDivider;

  const _ProfileListTile({
    required this.emoji,
    required this.title,
    required this.onTap,
    required this.showDivider,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Text(emoji,
                    style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textLight1,
                    ),
                  ),
                ),
                const Text('›',
                    style: TextStyle(
                        fontSize: 20,
                        color: AppColors.textLight3)),
              ],
            ),
          ),
        ),
        if (showDivider)
          const Divider(
              height: 1,
              indent: 50,
              endIndent: 0,
              color: AppColors.borderLight),
      ],
    );
  }
}

class _ProfileListTileWithTrailing extends StatelessWidget {
  final String emoji;
  final String title;
  final String trailing;
  final VoidCallback onTap;
  final bool showDivider;

  const _ProfileListTileWithTrailing({
    required this.emoji,
    required this.title,
    required this.trailing,
    required this.onTap,
    required this.showDivider,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Text(emoji,
                    style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textLight1,
                    ),
                  ),
                ),
                Text(
                  trailing,
                  style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textLight3),
                ),
                const SizedBox(width: 4),
                const Text('›',
                    style: TextStyle(
                        fontSize: 20,
                        color: AppColors.textLight3)),
              ],
            ),
          ),
        ),
        if (showDivider)
          const Divider(
              height: 1,
              indent: 50,
              endIndent: 0,
              color: AppColors.borderLight),
      ],
    );
  }
}
