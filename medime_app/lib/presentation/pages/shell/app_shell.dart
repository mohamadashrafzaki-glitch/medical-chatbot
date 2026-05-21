import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/l10n/app_localizations.dart';

class AppShell extends StatefulWidget {
  final Widget child;
  const AppShell({super.key, required this.child});
  @override State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _stt = SpeechToText();
  bool _isListening = false;

  int _getIndex(String location) {
    if (location == '/') return 0;
    if (location.startsWith('/schedule')) return 1;
    if (location.startsWith('/medications')) return 2;
    if (location.startsWith('/family')) return 3;
    if (location.startsWith('/settings')) return 4;
    return -1;
  }

  Future<void> _toggleMic(BuildContext ctx) async {
    final messenger = ScaffoldMessenger.of(ctx);
    if (_isListening) {
      await _stt.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    final available = await _stt.initialize(
      onError: (_) { if (mounted) setState(() => _isListening = false); },
    );
    if (!available) {
      if (mounted) messenger.showSnackBar(const SnackBar(content: Text('Microphone unavailable')));
      return;
    }
    if (mounted) setState(() => _isListening = true);
    await _stt.listen(
      onResult: (r) {
        if (!r.finalResult) return;
        if (mounted) setState(() => _isListening = false);
        final words = r.recognizedWords.toLowerCase();
        if (!mounted) return;
        if (words.contains('book') || words.contains('appointment')) {
          ctx.go('/booking');
        } else if (words.contains('order') || words.contains('pharmacy') || words.contains('medication')) {
          ctx.go('/pharmacy-order');
        } else {
          messenger.showSnackBar(const SnackBar(
            content: Text('Say "book appointment" or "order medication"'),
          ));
        }
      },
      listenOptions: SpeechListenOptions(cancelOnError: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = GoRouterState.of(context).uri.toString();
    final index = _getIndex(loc);
    final l = AppLocalizations.of(context);

    return Scaffold(
      body: widget.child,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 20, offset: const Offset(0, -4))],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavItem(icon: Icons.home_rounded, label: l.t('home'), isSelected: index == 0,
                    onTap: () => context.go('/')),
                _NavItem(icon: Icons.calendar_month_rounded, label: l.t('schedule'), isSelected: index == 1,
                    onTap: () => context.go('/schedule')),
                // Center mic button
                Tooltip(
                  message: _isListening ? 'Stop listening' : 'Voice command',
                  child: GestureDetector(
                    onTap: () => _toggleMic(context),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 56, height: 56,
                      decoration: BoxDecoration(
                        color: _isListening ? AppColors.error : null,
                        gradient: _isListening ? null : const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(
                          color: (_isListening ? AppColors.error : AppColors.primary).withOpacity(0.4),
                          blurRadius: 12, offset: const Offset(0, 4),
                        )],
                      ),
                      child: Icon(
                        _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                        color: Colors.white, size: 28,
                      ),
                    ),
                  ),
                ),
                _NavItem(icon: Icons.medication_rounded, label: l.t('meds'), isSelected: index == 2,
                    onTap: () => context.go('/medications')),
                _NavItem(icon: Icons.people_rounded, label: l.t('family'), isSelected: index == 3,
                    onTap: () => context.go('/family')),
                _NavItem(icon: Icons.settings_outlined, label: l.t('settings'), isSelected: index == 4,
                    onTap: () => context.go('/settings')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavItem({required this.icon, required this.label, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: 48,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: isSelected ? AppColors.primary : AppColors.textSecondary, size: 24),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(
                fontSize: 11, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? AppColors.primary : AppColors.textSecondary,
              )),
            ],
          ),
        ),
      ),
    );
  }
}
