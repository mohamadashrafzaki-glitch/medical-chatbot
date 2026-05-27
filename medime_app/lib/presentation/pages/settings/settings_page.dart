import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_theme.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/locale/locale_bloc.dart';
import '../../blocs/theme/theme_cubit.dart';
import '../../widgets/widgets.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _pushEnabled = true;
  bool _emailEnabled = false;

  String _themeName(ThemeMode mode) => switch (mode) {
        ThemeMode.dark => 'Dark',
        ThemeMode.light => 'Light',
        _ => 'System',
      };

  @override
  Widget build(BuildContext context) {
    final localeLang = context
        .watch<LocaleBloc>()
        .state
        .locale
        .languageCode;
    final langLabel = localeLang == 'ar' ? 'Arabic' : 'English';

    final themeMode =
        context.watch<ThemeCubit>().state.mode;
    final themeLabel = _themeName(themeMode);

    return BlocListener<AuthBloc, AuthState>(
      bloc: GetIt.I<AuthBloc>(),
      listener: (context, state) {
        if (state is AccountDeleted || state is Unauthenticated) {
          context.go('/login');
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.bgLight,
        body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child:
                GradientHeader(title: 'Settings', bottomPadding: 20),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // NOTIFICATIONS
                _SectionLabel(label: 'NOTIFICATIONS'),
                const SizedBox(height: 10),
                _SettingsCard(
                  children: [
                    _ToggleRow(
                      label: 'Push Notifications',
                      value: _pushEnabled,
                      onChanged: (v) =>
                          setState(() => _pushEnabled = v),
                    ),
                    const _Divider(),
                    _ToggleRow(
                      label: 'Email Reminders',
                      value: _emailEnabled,
                      onChanged: (v) =>
                          setState(() => _emailEnabled = v),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // ACCOUNT
                _SectionLabel(label: 'ACCOUNT'),
                const SizedBox(height: 10),
                _SettingsCard(
                  children: [
                    _NavRow(
                      label: 'Change Password',
                      onTap: () =>
                          context.go('/security-settings'),
                    ),
                    const _Divider(),
                    _NavRow(
                      label: 'Language',
                      trailing: Text('$langLabel ›',
                          style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textLight3)),
                      onTap: () => context
                          .read<LocaleBloc>()
                          .toggleLocale(),
                    ),
                    const _Divider(),
                    _NavRow(
                      label: 'Theme',
                      trailing: Text('$themeLabel ›',
                          style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textLight3)),
                      onTap: () {
                        final next =
                            switch (themeMode) {
                          ThemeMode.light => ThemeMode.dark,
                          ThemeMode.dark => ThemeMode.system,
                          _ => ThemeMode.light,
                        };
                        context
                            .read<ThemeCubit>()
                            .setTheme(next);
                      },
                    ),
                    const _Divider(),
                    _NavRow(
                      label: 'Security Settings',
                      onTap: () =>
                          context.go('/security-settings'),
                    ),
                    const _Divider(),
                    _NavRow(
                      label: 'Clear Saved Credentials',
                      labelColor: AppColors.danger,
                      showChevron: false,
                      onTap: () => _showClearDialog(context),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // APP
                _SectionLabel(label: 'APP'),
                const SizedBox(height: 10),
                _SettingsCard(
                  children: [
                    _NavRow(
                        label: 'Privacy Policy',
                        onTap: () async {
                          final uri = Uri.parse('https://medime.dev/privacy-policy');
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          }
                        }),
                    const _Divider(),
                    const Padding(
                      padding: EdgeInsets.symmetric(
                          horizontal: 16, vertical: 16),
                      child: Row(
                        children: [
                          Text('Version 2.0.0',
                              style: TextStyle(
                                  fontSize: 15,
                                  color: AppColors.textLight2)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // LOGOUT
                GestureDetector(
                  onTap: () =>
                      GetIt.I<AuthBloc>().add(LogoutRequested()),
                  child: Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color:
                              AppColors.danger.withOpacity(0.25)),
                    ),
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
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () => _showDeleteAccountDialog(context),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.danger.withOpacity(0.3)),
                    ),
                    child: const Center(
                      child: Text(
                        'Delete Account',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    ),
    );
  }

  void _showDeleteAccountDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Delete Account',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.danger),
        ),
        content: const Text(
          'This will permanently delete your account and all associated health data. This action cannot be undone.',
          style: TextStyle(fontSize: 14, color: AppColors.textLight2, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textLight3)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              GetIt.I<AuthBloc>().add(DeleteAccountRequested());
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showClearDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceLight,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: const Text('Clear Credentials',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textLight1)),
        content: const Text(
            'This will remove all saved login credentials from this device.',
            style: TextStyle(
                fontSize: 14, color: AppColors.textLight2)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel',
                style:
                    TextStyle(color: AppColors.textLight3)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Clear',
                style: TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.textLight3,
          letterSpacing: 0.8),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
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
          children: children),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
        height: 1,
        color: AppColors.borderLight,
        indent: 16,
        endIndent: 16);
  }
}

class _ToggleRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleRow(
      {required this.label,
      required this.value,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textLight1)),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: AppColors.teal,
            activeTrackColor: AppColors.teal.withOpacity(0.3),
            inactiveThumbColor: AppColors.textLight3,
            inactiveTrackColor: AppColors.borderLight,
          ),
        ],
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  final String label;
  final Color? labelColor;
  final Widget? trailing;
  final bool showChevron;
  final VoidCallback onTap;

  const _NavRow({
    required this.label,
    this.labelColor,
    this.trailing,
    this.showChevron = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: labelColor ?? AppColors.textLight1,
                ),
              ),
            ),
            if (trailing != null) trailing!,
            if (showChevron && trailing == null)
              const Icon(Icons.chevron_right,
                  color: AppColors.textLight3, size: 20),
          ],
        ),
      ),
    );
  }
}
