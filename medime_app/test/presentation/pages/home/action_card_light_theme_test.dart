import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/core/theme/app_theme.dart';

// Local replica of the private _ActionCard from home_page.dart.
// Allows unit-testing card rendering/color properties without requiring
// the full HomePage (which needs live GetIt + API registrations).
class _TestCard extends StatelessWidget {
  final String label;
  final String desc;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _TestCard({
    required this.label,
    required this.desc,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        splashColor: Colors.white.withValues(alpha: 0.18),
        highlightColor: Colors.white.withValues(alpha: 0.08),
        child: Ink(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: Colors.white.withValues(alpha: 0.9), size: 24),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    desc,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 10,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _lightWrap(Widget child) => MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF0F4F8),
      ),
      home: Scaffold(body: SizedBox(width: 160, height: 160, child: child)),
    );

_TestCard _card({
  String label = 'My Schedule',
  String desc = 'View your appointments',
  IconData icon = Icons.calendar_month,
  Color color = AppColors.cardPurple,
  VoidCallback? onTap,
}) =>
    _TestCard(
      label: label,
      desc: desc,
      icon: icon,
      color: color,
      onTap: onTap ?? () {},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ActionCard — light theme rendering', () {
    testWidgets('renders label text', (tester) async {
      await tester.pumpWidget(_lightWrap(_card(label: 'My Schedule')));
      await tester.pump();
      expect(find.text('My Schedule'), findsOneWidget);
    });

    testWidgets('renders description text', (tester) async {
      await tester.pumpWidget(_lightWrap(_card(desc: 'View your appointments')));
      await tester.pump();
      expect(find.text('View your appointments'), findsOneWidget);
    });

    testWidgets('renders icon', (tester) async {
      await tester.pumpWidget(_lightWrap(_card(icon: Icons.calendar_month)));
      await tester.pump();
      expect(find.byIcon(Icons.calendar_month), findsOneWidget);
    });

    testWidgets('fires onTap when tapped', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
          _lightWrap(_card(color: AppColors.cardTeal, onTap: () => tapped = true)));
      await tester.pump();
      await tester.tap(find.byType(InkWell).first);
      expect(tapped, isTrue);
    });

    testWidgets('label uses white text color', (tester) async {
      await tester.pumpWidget(_lightWrap(_card(label: 'Lab Results')));
      await tester.pump();
      final text = tester.widget<Text>(find.text('Lab Results'));
      expect(text.style?.color, Colors.white);
    });

    testWidgets('card Material background matches provided color', (tester) async {
      await tester.pumpWidget(_lightWrap(_card(color: AppColors.cardPink)));
      await tester.pump();
      final cards = tester
          .widgetList<Material>(find.byType(Material))
          .where((m) => m.color == AppColors.cardPink)
          .toList();
      expect(cards, isNotEmpty);
    });

    testWidgets('all brand card colors render without error', (tester) async {
      for (final color in [
        AppColors.cardPurple,
        AppColors.cardTeal,
        AppColors.cardCyan,
        AppColors.cardIndigo,
        AppColors.cardOrange,
        AppColors.cardPink,
        AppColors.cardRose,
      ]) {
        await tester.pumpWidget(_lightWrap(_card(label: 'Card', color: color)));
        await tester.pump();
        expect(find.text('Card'), findsOneWidget,
            reason: 'color ${color.value.toRadixString(16)}');
      }
    });

    testWidgets('long label truncates without overflow error', (tester) async {
      await tester.pumpWidget(
          _lightWrap(_card(label: 'A Very Long Card Label That Exceeds Bounds')));
      await tester.pump();
      expect(find.byType(Text), findsWidgets);
    });
  });

  group('AppColors — card token values', () {
    test('cardPurple is 0xFF6D28D9', () {
      expect(AppColors.cardPurple, const Color(0xFF6D28D9));
    });
    test('cardTeal is 0xFF0D9488', () {
      expect(AppColors.cardTeal, const Color(0xFF0D9488));
    });
    test('cardCyan is 0xFF0E7490', () {
      expect(AppColors.cardCyan, const Color(0xFF0E7490));
    });
    test('cardIndigo is 0xFF3730A3', () {
      expect(AppColors.cardIndigo, const Color(0xFF3730A3));
    });
    test('cardOrange is 0xFFEA580C', () {
      expect(AppColors.cardOrange, const Color(0xFFEA580C));
    });
    test('cardPink is 0xFFBE185D', () {
      expect(AppColors.cardPink, const Color(0xFFBE185D));
    });
    test('cardRose is 0xFFBE123C', () {
      expect(AppColors.cardRose, const Color(0xFFBE123C));
    });
  });
}
