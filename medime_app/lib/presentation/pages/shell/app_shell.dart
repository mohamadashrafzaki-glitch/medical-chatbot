import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/socket_service.dart';
import '../../../core/theme/app_theme.dart';
import '../auth/login_approval_prompt.dart';

class AppShell extends StatefulWidget {
  final Widget child;
  const AppShell({super.key, required this.child});

  static const _tabs = [
    _TabItem(icon: Icons.home_outlined,           activeIcon: Icons.home_rounded,          labelKey: 'home',     route: '/'),
    _TabItem(icon: Icons.calendar_month_outlined, activeIcon: Icons.calendar_month_rounded, labelKey: 'schedule', route: '/schedule'),
    _TabItem(icon: Icons.smart_toy_outlined,      activeIcon: Icons.smart_toy,             labelKey: 'doctorBot', route: '/chatbot'),
    _TabItem(icon: Icons.medication_outlined,     activeIcon: Icons.medication_rounded,    labelKey: 'meds',     route: '/medications'),
    _TabItem(icon: Icons.person_outline_rounded,  activeIcon: Icons.person_rounded,        labelKey: 'profile',  route: '/profile'),
  ];

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late final SocketService _socket;

  @override
  void initState() {
    super.initState();
    _socket = GetIt.I<SocketService>();
    _connectAndListen();
  }

  Future<void> _connectAndListen() async {
    await _socket.connect();
    if (!mounted) return;
    _socket.on('appointment_completed', _onAppointmentCompleted);
    _socket.on('referral_result_ready', _onReferralResultReady);
    _socket.on('login_approval_requested', _onLoginApprovalRequested);
  }

  @override
  void dispose() {
    _socket.off('appointment_completed');
    _socket.off('referral_result_ready');
    _socket.off('login_approval_requested');
    _socket.disconnect();
    super.dispose();
  }

  void _onAppointmentCompleted(dynamic data) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).t('visitComplete')),
        action: SnackBarAction(
          label: AppLocalizations.of(context).t('viewAction'),
          onPressed: () => context.push('/appointments'),
        ),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  void _onLoginApprovalRequested(dynamic data) {
    if (!mounted) return;
    final map = data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
    showLoginApprovalPrompt(
      context,
      approvalId: (map['approvalId'] as String?) ?? '',
      ip: map['ip'] as String?,
      userAgent: map['userAgent'] as String?,
      createdAt: map['createdAt'] as String?,
    );
  }

  void _onReferralResultReady(dynamic data) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).t('labResultsAvailable')),
        action: SnackBarAction(
          label: AppLocalizations.of(context).t('viewAction'),
          // Lab results land in the medical-history grouped feed (medical_histories
          // table), not /lab-results which reads the legacy reports table.
          onPressed: () => context.push('/medical-history'),
        ),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  int _currentIndex(BuildContext context) {
    final loc = GoRouterState.of(context).matchedLocation;
    for (var i = 0; i < AppShell._tabs.length; i++) {
      if (loc == AppShell._tabs[i].route ||
          loc.startsWith('${AppShell._tabs[i].route}/')) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final idx = _currentIndex(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.bgLight,
        body: widget.child,
        bottomNavigationBar: _BottomNav(
          currentIndex: idx,
          onTap: (i) => context.go(AppShell._tabs[i].route),
          tabs: AppShell._tabs,
        ),
      ),
    );
  }
}

class _TabItem {
  final IconData icon;
  final IconData activeIcon;
  final String labelKey;
  final String route;
  const _TabItem({
    required this.icon,
    required this.activeIcon,
    required this.labelKey,
    required this.route,
  });
}

class _BottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<_TabItem> tabs;

  const _BottomNav({
    required this.currentIndex,
    required this.onTap,
    required this.tabs,
  });

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceLight,
        border: Border(top: BorderSide(color: AppColors.borderLight)),
      ),
      padding: EdgeInsets.only(bottom: bottom),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final selected = i == currentIndex;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      selected ? tabs[i].activeIcon : tabs[i].icon,
                      size: 24,
                      color: selected ? AppColors.primary : AppColors.textLight3,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      AppLocalizations.of(context).t(tabs[i].labelKey),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? AppColors.primary : AppColors.textLight3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
