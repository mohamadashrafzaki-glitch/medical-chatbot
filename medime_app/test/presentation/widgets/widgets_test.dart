import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/presentation/widgets/widgets.dart';

void main() {
  group('AppEmptyState', () {
    testWidgets('renders icon and title', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: AppEmptyState(icon: Icons.history_rounded, title: 'No history yet')),
      ));
      expect(find.byIcon(Icons.history_rounded), findsOneWidget);
      expect(find.text('No history yet'), findsOneWidget);
    });

    testWidgets('renders subtitle when provided', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: AppEmptyState(
            icon: Icons.history_rounded,
            title: 'Empty',
            subtitle: 'Nothing here',
          ),
        ),
      ));
      expect(find.text('Nothing here'), findsOneWidget);
    });

    testWidgets('renders action widget when provided', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: AppEmptyState(
            icon: Icons.history_rounded,
            title: 'Empty',
            action: ElevatedButton(onPressed: () {}, child: const Text('Retry')),
          ),
        ),
      ));
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('omits subtitle when not provided', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: AppEmptyState(icon: Icons.history_rounded, title: 'Empty')),
      ));
      // Only 1 Text widget (title only)
      expect(find.byType(Text), findsOneWidget);
    });
  });

  group('AppErrorState', () {
    testWidgets('renders message and retry button', (tester) async {
      bool retried = false;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: AppErrorState(
            message: 'Load failed',
            onRetry: () => retried = true,
          ),
        ),
      ));
      expect(find.text('Load failed'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retried, isTrue);
    });

    testWidgets('omits retry button when onRetry is null', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: AppErrorState(message: 'Error')),
      ));
      expect(find.text('Retry'), findsNothing);
    });
  });

  group('AppStatusBadge', () {
    testWidgets('renders label with correct text', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: AppStatusBadge(label: 'CONFIRMED', color: Colors.teal),
        ),
      ));
      expect(find.text('CONFIRMED'), findsOneWidget);
    });

    testWidgets('applies custom fontSize', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: AppStatusBadge(label: 'PENDING', color: Colors.orange, fontSize: 9),
        ),
      ));
      final text = tester.widget<Text>(find.text('PENDING'));
      expect(text.style?.fontSize, 9);
    });
  });

  group('AppIconBadge', () {
    testWidgets('renders icon', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: AppIconBadge(icon: Icons.science, color: Colors.teal),
        ),
      ));
      expect(find.byIcon(Icons.science), findsOneWidget);
    });
  });

  group('AppListCard', () {
    testWidgets('renders child', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: AppListCard(child: Text('Card content')),
        ),
      ));
      expect(find.text('Card content'), findsOneWidget);
    });

    testWidgets('fires onTap when tapped', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: AppListCard(
            onTap: () => tapped = true,
            child: const Text('Tap me'),
          ),
        ),
      ));
      await tester.tap(find.text('Tap me'));
      expect(tapped, isTrue);
    });
  });

  group('AppSectionHeader', () {
    testWidgets('renders title', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: AppSectionHeader(title: 'Family Members', color: Colors.green),
        ),
      ));
      expect(find.text('Family Members'), findsOneWidget);
    });

    testWidgets('renders count badge when count provided', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: AppSectionHeader(title: 'Pending', color: Colors.blue, count: 3),
        ),
      ));
      expect(find.text('3'), findsOneWidget);
    });
  });

  group('AppBottomSheetHandle', () {
    testWidgets('renders without error', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: Center(child: AppBottomSheetHandle())),
      ));
      expect(find.byType(AppBottomSheetHandle), findsOneWidget);
    });
  });

  group('AppShimmerBox', () {
    testWidgets('renders animated box without error', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: AppShimmerBox(width: 100, height: 20),
        ),
      ));
      expect(find.byType(AppShimmerBox), findsOneWidget);
    });
  });
}
