import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';

class AppShell extends StatelessWidget {
  final Widget child;
  const AppShell({super.key, required this.child});

  int _getIndex(String location) {
    if (location == '/') return 0;
    if (location.startsWith('/booking')) return 1;
    if (location.startsWith('/medical-history')) return 2;
    if (location.startsWith('/profile')) return 3;
    return -1;
  }

  @override
  Widget build(BuildContext context) {
    final loc = GoRouterState.of(context).uri.toString();
    final index = _getIndex(loc);

    return Scaffold(
      body: child,
      bottomNavigationBar: _AppBottomNav(currentIndex: index),
    );
  }
}

/// Custom bottom navigation bar matching the ui-proposal-4-screens.html spec:
/// - Height: 80px total (including 12px bottom padding for safe area)
/// - Background: white (#fff / --surface)
/// - Top border: 1px solid #e2e8f0 (--border)
/// - Active color: #0d9488 (--primary)
/// - Inactive color: #6b7280 (--text3)
/// - Icon 22px, label 10px semibold, 3px gap between icon and label
/// - min-width 56px per item
class _AppBottomNav extends StatelessWidget {
  final int currentIndex;
  const _AppBottomNav({required this.currentIndex});

  static const _items = [
    _NavSpec(
      label: 'Home',
      route: '/',
      activeIcon: _HomeIcon(active: true),
      inactiveIcon: _HomeIcon(active: false),
    ),
    _NavSpec(
      label: 'Book',
      route: '/booking',
      activeIcon: _CalendarIcon(active: true),
      inactiveIcon: _CalendarIcon(active: false),
    ),
    _NavSpec(
      label: 'History',
      route: '/medical-history',
      activeIcon: _HistoryIcon(active: true),
      inactiveIcon: _HistoryIcon(active: false),
    ),
    _NavSpec(
      label: 'Profile',
      route: '/profile',
      activeIcon: _ProfileIcon(active: true),
      inactiveIcon: _ProfileIcon(active: false),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 80,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: _kBorderTop, width: 1),
        ),
      ),
      child: Padding(
        // 12px bottom padding for safe area (matches HTML spec padding-bottom:12px)
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: List.generate(_items.length, (i) {
            final item = _items[i];
            final active = currentIndex == i;
            return _NavTile(
              spec: item,
              active: active,
              onTap: () => context.go(item.route),
            );
          }),
        ),
      ),
    );
  }
}

class _NavSpec {
  final String label;
  final String route;
  final Widget activeIcon;
  final Widget inactiveIcon;
  const _NavSpec({
    required this.label,
    required this.route,
    required this.activeIcon,
    required this.inactiveIcon,
  });
}

class _NavTile extends StatelessWidget {
  final _NavSpec spec;
  final bool active;
  final VoidCallback onTap;

  const _NavTile({required this.spec, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : _kInactive;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 56),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            active ? spec.activeIcon : spec.inactiveIcon,
            const SizedBox(height: 3),
            Text(
              spec.label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: color,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Design tokens (matching ui-proposal-4-screens.html CSS variables) ────────
const _kInactive = Color(0xFF6B7280); // --text3
const _kBorderTop = Color(0xFFE2E8F0); // --border

// ── SVG-faithful icon widgets (22×22, stroke-width 2, linecap/linejoin round) ──

const _kIconSize = 22.0;
const _kStroke = 2.0;

/// Home icon: house shape matching HTML SVG path
class _HomeIcon extends StatelessWidget {
  final bool active;
  const _HomeIcon({required this.active});

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : _kInactive;
    return SizedBox(
      width: _kIconSize,
      height: _kIconSize,
      child: CustomPaint(painter: _HomePainter(color: color)),
    );
  }
}

class _HomePainter extends CustomPainter {
  final Color color;
  const _HomePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final paint = Paint()
      ..color = color
      ..strokeWidth = _kStroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // M3 9l9-7 9 7v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z
    final house = Path()
      ..moveTo(3 * s, 9 * s)
      ..lineTo(12 * s, 2 * s)
      ..lineTo(21 * s, 9 * s)
      ..lineTo(21 * s, 20 * s)
      ..cubicTo(21 * s, 21.1 * s, 20.1 * s, 22 * s, 19 * s, 22 * s)
      ..lineTo(5 * s, 22 * s)
      ..cubicTo(3.9 * s, 22 * s, 3 * s, 21.1 * s, 3 * s, 20 * s)
      ..close();
    canvas.drawPath(house, paint);

    // Door: polyline points="9,22 9,12 15,12 15,22"
    final door = Path()
      ..moveTo(9 * s, 22 * s)
      ..lineTo(9 * s, 12 * s)
      ..lineTo(15 * s, 12 * s)
      ..lineTo(15 * s, 22 * s);
    canvas.drawPath(door, paint);
  }

  @override
  bool shouldRepaint(_HomePainter old) => old.color != color;
}

/// Book/Calendar icon: rect with two vertical lines at top + horizontal line
class _CalendarIcon extends StatelessWidget {
  final bool active;
  const _CalendarIcon({required this.active});

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : _kInactive;
    return SizedBox(
      width: _kIconSize,
      height: _kIconSize,
      child: CustomPaint(painter: _CalendarPainter(color: color)),
    );
  }
}

class _CalendarPainter extends CustomPainter {
  final Color color;
  const _CalendarPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final paint = Paint()
      ..color = color
      ..strokeWidth = _kStroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // rect x="3" y="4" width="18" height="18" rx="2"
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(3 * s, 4 * s, 18 * s, 18 * s),
      Radius.circular(2 * s),
    );
    canvas.drawRRect(rrect, paint);

    // line x1="16" y1="2" x2="16" y2="6"
    canvas.drawLine(Offset(16 * s, 2 * s), Offset(16 * s, 6 * s), paint);
    // line x1="8" y1="2" x2="8" y2="6"
    canvas.drawLine(Offset(8 * s, 2 * s), Offset(8 * s, 6 * s), paint);
    // line x1="3" y1="10" x2="21" y2="10"
    canvas.drawLine(Offset(3 * s, 10 * s), Offset(21 * s, 10 * s), paint);
  }

  @override
  bool shouldRepaint(_CalendarPainter old) => old.color != color;
}

/// History icon: document/file shape
class _HistoryIcon extends StatelessWidget {
  final bool active;
  const _HistoryIcon({required this.active});

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : _kInactive;
    return SizedBox(
      width: _kIconSize,
      height: _kIconSize,
      child: CustomPaint(painter: _HistoryPainter(color: color)),
    );
  }
}

class _HistoryPainter extends CustomPainter {
  final Color color;
  const _HistoryPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final paint = Paint()
      ..color = color
      ..strokeWidth = _kStroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z
    final doc = Path()
      ..moveTo(14 * s, 2 * s)
      ..lineTo(6 * s, 2 * s)
      ..cubicTo(4.9 * s, 2 * s, 4 * s, 2.9 * s, 4 * s, 4 * s)
      ..lineTo(4 * s, 20 * s)
      ..cubicTo(4 * s, 21.1 * s, 4.9 * s, 22 * s, 6 * s, 22 * s)
      ..lineTo(18 * s, 22 * s)
      ..cubicTo(19.1 * s, 22 * s, 20 * s, 21.1 * s, 20 * s, 20 * s)
      ..lineTo(20 * s, 8 * s)
      ..close();
    canvas.drawPath(doc, paint);

    // polyline points="14,2 14,8 20,8"
    final fold = Path()
      ..moveTo(14 * s, 2 * s)
      ..lineTo(14 * s, 8 * s)
      ..lineTo(20 * s, 8 * s);
    canvas.drawPath(fold, paint);
  }

  @override
  bool shouldRepaint(_HistoryPainter old) => old.color != color;
}

/// Profile icon: circle head + body arc
class _ProfileIcon extends StatelessWidget {
  final bool active;
  const _ProfileIcon({required this.active});

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : _kInactive;
    return SizedBox(
      width: _kIconSize,
      height: _kIconSize,
      child: CustomPaint(painter: _ProfilePainter(color: color)),
    );
  }
}

class _ProfilePainter extends CustomPainter {
  final Color color;
  const _ProfilePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final paint = Paint()
      ..color = color
      ..strokeWidth = _kStroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2
    final body = Path()
      ..moveTo(20 * s, 21 * s)
      ..lineTo(20 * s, 19 * s)
      ..cubicTo(20 * s, 16.8 * s, 18.2 * s, 15 * s, 16 * s, 15 * s)
      ..lineTo(8 * s, 15 * s)
      ..cubicTo(5.8 * s, 15 * s, 4 * s, 16.8 * s, 4 * s, 19 * s)
      ..lineTo(4 * s, 21 * s);
    canvas.drawPath(body, paint);

    // circle cx="12" cy="7" r="4"
    canvas.drawCircle(Offset(12 * s, 7 * s), 4 * s, paint);
  }

  @override
  bool shouldRepaint(_ProfilePainter old) => old.color != color;
}
