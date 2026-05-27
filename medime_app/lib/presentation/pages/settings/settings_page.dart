import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final localeLang =
        context.watch<LocaleBloc>().state.locale.languageCode;
    final themeMode = context.watch<ThemeCubit>().state.mode;

    return Scaffold(
      backgroundColor: cs.surfaceContainerHighest,
      body: ListView(
        children: [
          GradientHeader(title: 'Settings', bottomPadding: 20),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── NOTIFICATIONS ─────────────────────────────────────────
                _SectionLabel(label: 'NOTIFICATIONS', cs: cs),
                const SizedBox(height: 10),
                _SettingsCard(
                  cs: cs,
                  children: [
                    _ToggleRow(
                      label: 'Push Notifications',
                      value: _pushEnabled,
                      onChanged: (v) => setState(() => _pushEnabled = v),
                      cs: cs,
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // ── LANGUAGE ──────────────────────────────────────────────
                _SectionLabel(label: 'LANGUAGE', cs: cs),
                const SizedBox(height: 10),
                _SettingsCard(
                  cs: cs,
                  children: [
                    _SelectRow(
                      label: 'English',
                      selected: localeLang == 'en',
                      onTap: () =>
                          context.read<LocaleBloc>().setLocale('en'),
                      cs: cs,
                    ),
                    _Divider(cs: cs),
                    _SelectRow(
                      label: 'عربي',
                      selected: localeLang == 'ar',
                      onTap: () =>
                          context.read<LocaleBloc>().setLocale('ar'),
                      cs: cs,
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // ── APPEARANCE ────────────────────────────────────────────
                _SectionLabel(label: 'APPEARANCE', cs: cs),
                const SizedBox(height: 10),
                _SettingsCard(
                  cs: cs,
                  children: [
                    _SelectRow(
                      label: 'System',
                      selected: themeMode == ThemeMode.system,
                      onTap: () => context
                          .read<ThemeCubit>()
                          .setTheme(ThemeMode.system),
                      cs: cs,
                    ),
                    _Divider(cs: cs),
                    _SelectRow(
                      label: 'Light',
                      selected: themeMode == ThemeMode.light,
                      onTap: () => context
                          .read<ThemeCubit>()
                          .setTheme(ThemeMode.light),
                      cs: cs,
                    ),
                    _Divider(cs: cs),
                    _SelectRow(
                      label: 'Dark',
                      selected: themeMode == ThemeMode.dark,
                      onTap: () => context
                          .read<ThemeCubit>()
                          .setTheme(ThemeMode.dark),
                      cs: cs,
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // ── ACCOUNT ───────────────────────────────────────────────
                _SectionLabel(label: 'ACCOUNT', cs: cs),
                const SizedBox(height: 10),
                _SettingsCard(
                  cs: cs,
                  children: [
                    _NavRow(
                      label: 'My Profile',
                      onTap: () => context.go('/profile'),
                      cs: cs,
                    ),
                    _Divider(cs: cs),
                    _NavRow(
                      label: 'Security Settings',
                      onTap: () => context.go('/security-settings'),
                      cs: cs,
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                // ── LOG OUT ───────────────────────────────────────────────
                GestureDetector(
                  onTap: () => GetIt.I<AuthBloc>().add(LogoutRequested()),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: AppColors.danger.withOpacity(0.25)),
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

                // ── DELETE ACCOUNT ────────────────────────────────────────
                GestureDetector(
                  onTap: () => _showDeleteAccountDialog(context),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: AppColors.danger.withOpacity(0.3)),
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

                // ── DEVELOPER (debug only) ────────────────────────────────
                if (kDebugMode) ...[
                  const SizedBox(height: 24),
                  _SectionLabel(label: 'DEVELOPER', cs: cs),
                  const SizedBox(height: 10),
                  _SettingsCard(
                    cs: cs,
                    children: [
                      _NavRow(
                        label: 'Clear Credentials',
                        labelColor: AppColors.danger,
                        showChevron: false,
                        onTap: () => _showClearDialog(context),
                        cs: cs,
                      ),
                    ],
                  ),
                ],
              ],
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
              color: AppColors.danger),
        ),
        content: const Text(
          'This will permanently delete your account and all associated '
          'health data. This action cannot be undone.',
          style: TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              GetIt.I<AuthBloc>().add(DeleteAccountRequested());
            },
            child: const Text('Delete',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showClearDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('[DEV] Clear Credentials'),
        content: const Text(
            'This will remove all saved login credentials from this device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'Clear',
              style: TextStyle(
                  color: AppColors.danger, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Private widgets ───────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String label;
  final ColorScheme cs;
  const _SectionLabel({required this.label, required this.cs});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: cs.onSurfaceVariant,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  final ColorScheme cs;
  const _SettingsCard({required this.children, required this.cs});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outline.withOpacity(0.5)),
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
  final ColorScheme cs;
  const _Divider({required this.cs});

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      color: cs.outline.withOpacity(0.3),
      indent: 16,
      endIndent: 16,
    );
  }
}

class _SelectRow extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final ColorScheme cs;

  const _SelectRow({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.cs,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: selected ? cs.primary : cs.onSurface,
                ),
              ),
            ),
            if (selected)
              Icon(Icons.check_rounded, color: cs.primary, size: 18),
          ],
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final ColorScheme cs;

  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.cs,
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
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: cs.onSurface,
              ),
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: cs.primary,
            activeTrackColor: cs.primaryContainer,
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
  final ColorScheme cs;

  const _NavRow({
    required this.label,
    this.labelColor,
    this.trailing,
    this.showChevron = true,
    required this.onTap,
    required this.cs,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: labelColor ?? cs.onSurface,
                ),
              ),
            ),
            if (trailing != null) trailing!,
            if (showChevron && trailing == null)
              Icon(Icons.chevron_right,
                  color: cs.onSurfaceVariant, size: 20),
          ],
        ),
      ),
    );
  }
}
