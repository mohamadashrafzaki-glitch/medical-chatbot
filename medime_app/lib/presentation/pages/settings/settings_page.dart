import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_theme.dart';
import '../../blocs/locale/locale_bloc.dart';
import '../../blocs/theme/theme_cubit.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _notificationsEnabled = prefs.getBool('notifications_enabled') ?? true;
      });
    }
  }

  Future<void> _setNotifications(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_enabled', value);
    if (mounted) setState(() => _notificationsEnabled = value);
  }

  Future<void> _clearDevCredentials() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Credentials'),
        content: const Text(
          '[DEV] This will delete stored tokens and return to login.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Clear',
              style: TextStyle(color: Colors.orange),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    const FlutterSecureStorage().deleteAll();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final localeState = context.watch<LocaleBloc>().state;
    final themeState = context.watch<ThemeCubit>().state;
    final currentLang = localeState.locale.languageCode;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      backgroundColor: const Color(0xFFF8FAFC),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _SectionHeader(label: 'Language'),
          _SegmentedCard(
            children: [
              _SegmentOption(
                label: 'English',
                icon: Icons.language,
                selected: currentLang == 'en',
                onTap: () => context.read<LocaleBloc>().setLocale('en'),
              ),
              _SegmentOption(
                label: 'عربي',
                icon: Icons.translate,
                selected: currentLang == 'ar',
                onTap: () => context.read<LocaleBloc>().setLocale('ar'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SectionHeader(label: 'Appearance'),
          _SegmentedCard(
            children: [
              _SegmentOption(
                label: 'System',
                icon: Icons.brightness_auto_rounded,
                selected: themeState.mode == ThemeMode.system,
                onTap: () => context.read<ThemeCubit>().setTheme(ThemeMode.system),
              ),
              _SegmentOption(
                label: 'Light',
                icon: Icons.light_mode_rounded,
                selected: themeState.mode == ThemeMode.light,
                onTap: () => context.read<ThemeCubit>().setTheme(ThemeMode.light),
              ),
              _SegmentOption(
                label: 'Dark',
                icon: Icons.dark_mode_rounded,
                selected: themeState.mode == ThemeMode.dark,
                onTap: () => context.read<ThemeCubit>().setTheme(ThemeMode.dark),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SectionHeader(label: 'Notifications'),
          _SettingsCard(
            children: [
              _SwitchRow(
                icon: Icons.notifications_outlined,
                iconColor: AppColors.primary,
                label: 'Push Notifications',
                subtitle: 'Appointment reminders and alerts',
                value: _notificationsEnabled,
                onChanged: _setNotifications,
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SectionHeader(label: 'Account'),
          _SettingsCard(
            children: [
              _LinkRow(
                icon: Icons.person_outline,
                iconColor: const Color(0xFF3B82F6),
                label: 'My Profile',
                onTap: () => context.go('/profile'),
              ),
              const Divider(height: 1, indent: 52),
              _LinkRow(
                icon: Icons.lock_outline,
                iconColor: const Color(0xFF8B5CF6),
                label: 'Security Settings',
                onTap: () => context.go('/security-settings'),
              ),
            ],
          ),
          if (kDebugMode) ...[
            const SizedBox(height: 24),
            _SectionHeader(label: 'Developer'),
            _SettingsCard(
              children: [
                _LinkRow(
                  icon: Icons.delete_sweep_outlined,
                  iconColor: Colors.orange,
                  label: 'Clear Credentials',
                  onTap: _clearDevCredentials,
                ),
              ],
            ),
          ],
          const SizedBox(height: 32),
          Center(
            child: Text(
              'MediMe',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade400,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
        child: Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: Color(0xFF64748B),
          ),
        ),
      );
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 2),
            )
          ],
        ),
        child: Column(
          children: children,
        ),
      );
}

class _SegmentedCard extends StatelessWidget {
  final List<_SegmentOption> children;
  const _SegmentedCard({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 2),
            )
          ],
        ),
        padding: const EdgeInsets.all(8),
        child: Row(
          children: children.map((opt) => Expanded(child: opt)).toList(),
        ),
      );
}

class _SegmentOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? Colors.white : const Color(0xFF94A3B8),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : const Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
        ),
      );
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF94A3B8))),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeColor: AppColors.primary,
            ),
          ],
        ),
      );
}

class _LinkRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  const _LinkRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(label,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600)),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: Color(0xFF94A3B8), size: 20),
            ],
          ),
        ),
      );
}
