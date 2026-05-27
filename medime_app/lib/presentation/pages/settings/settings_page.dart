import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/locale/locale_bloc.dart';
import '../../blocs/theme/theme_cubit.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _pushEnabled = true;

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LocaleBloc>().state.locale.languageCode;
    final themeMode = context.watch<ThemeCubit>().state.mode;

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Settings',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
        children: [
          // ── NOTIFICATIONS ─────────────────────────────────────────────
          _SectionLabel(label: 'NOTIFICATIONS'),
          const SizedBox(height: 10),
          _SettingsCard(
            children: [
              _ToggleRow(
                label: 'Push Notifications',
                value: _pushEnabled,
                onChanged: (v) => setState(() => _pushEnabled = v),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // ── LANGUAGE ──────────────────────────────────────────────────
          _SectionLabel(label: 'LANGUAGE'),
          const SizedBox(height: 10),
          _SettingsCard(
            children: [
              _SelectableRow(
                label: 'English',
                selected: lang == 'en',
                onTap: () => context.read<LocaleBloc>().setLocale('en'),
              ),
              const _Divider(),
              _SelectableRow(
                label: 'عربي',
                selected: lang == 'ar',
                onTap: () => context.read<LocaleBloc>().setLocale('ar'),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // ── APPEARANCE ────────────────────────────────────────────────
          _SectionLabel(label: 'APPEARANCE'),
          const SizedBox(height: 10),
          _SettingsCard(
            children: [
              _SelectableRow(
                label: 'System',
                selected: themeMode == ThemeMode.system,
                onTap: () =>
                    context.read<ThemeCubit>().setTheme(ThemeMode.system),
              ),
              const _Divider(),
              _SelectableRow(
                label: 'Light',
                selected: themeMode == ThemeMode.light,
                onTap: () =>
                    context.read<ThemeCubit>().setTheme(ThemeMode.light),
              ),
              const _Divider(),
              _SelectableRow(
                label: 'Dark',
                selected: themeMode == ThemeMode.dark,
                onTap: () =>
                    context.read<ThemeCubit>().setTheme(ThemeMode.dark),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // ── ACCOUNT ───────────────────────────────────────────────────
          _SectionLabel(label: 'ACCOUNT'),
          const SizedBox(height: 10),
          _SettingsCard(
            children: [
              _NavRow(
                label: 'My Profile',
                onTap: () {
                  try {
                    context.go('/profile');
                  } catch (_) {}
                },
              ),
              const _Divider(),
              _NavRow(
                label: 'Security Settings',
                onTap: () {
                  try {
                    context.go('/security-settings');
                  } catch (_) {}
                },
              ),
            ],
          ),
          const SizedBox(height: 24),

          // ── DEVELOPER (debug only) ─────────────────────────────────────
          if (kDebugMode) ...[
            _SectionLabel(label: 'DEVELOPER'),
            const SizedBox(height: 10),
            _SettingsCard(
              children: [
                _NavRow(
                  label: 'Clear Credentials',
                  labelColor: AppColors.danger,
                  showChevron: false,
                  onTap: () => _showClearDialog(context),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],

          // ── LOG OUT ───────────────────────────────────────────────────
          GestureDetector(
            onTap: () {
              try {
                GetIt.I<AuthBloc>().add(LogoutRequested());
              } catch (_) {}
              try {
                context.go('/login');
              } catch (_) {}
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.danger.withOpacity(0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.danger.withOpacity(0.25),
                ),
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

          // ── DELETE ACCOUNT ────────────────────────────────────────────
          GestureDetector(
            onTap: () => _showDeleteAccountDialog(context),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.danger.withOpacity(0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.danger.withOpacity(0.3),
                ),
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
        ],
      ),
    );
  }

  void _showDeleteAccountDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Delete Account',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.danger,
          ),
        ),
        content: const Text(
          'This will permanently delete your account and all associated health data. This action cannot be undone.',
          style: TextStyle(
            fontSize: 14,
            color: AppColors.textLight2,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textLight3),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              try {
                GetIt.I<AuthBloc>().add(DeleteAccountRequested());
              } catch (_) {}
            },
            child: const Text(
              'Delete',
              style: TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  void _showClearDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceLight,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: const Text(
          '[DEV] Clear Saved Credentials',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textLight1,
          ),
        ),
        content: const Text(
          'This will remove all saved login credentials from this device.',
          style: TextStyle(fontSize: 14, color: AppColors.textLight2),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textLight3),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'Clear',
              style: TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Private widgets ────────────────────────────────────────────────────────────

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
        letterSpacing: 0.8,
      ),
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
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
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
      endIndent: 16,
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.textLight1,
              ),
            ),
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

class _SelectableRow extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SelectableRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight:
                      selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? AppColors.primary
                      : AppColors.textLight1,
                ),
              ),
            ),
            if (selected)
              const Icon(Icons.check_rounded,
                  color: AppColors.primary, size: 18),
          ],
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  final String label;
  final Color? labelColor;
  final bool showChevron;
  final VoidCallback onTap;

  const _NavRow({
    required this.label,
    this.labelColor,
    this.showChevron = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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
            if (showChevron)
              const Icon(Icons.chevron_right,
                  color: AppColors.textLight3, size: 20),
          ],
        ),
      ),
    );
  }
}
