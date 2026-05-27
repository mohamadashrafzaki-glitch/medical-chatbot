// Widget tests for AppShell Socket.IO event wiring.
//
// Verifies that AppShell registers appointment_completed and
// referral_result_ready handlers, and that each handler shows the
// correct SnackBar text + action.
//
// Run: flutter test test/presentation/pages/shell/app_shell_socket_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:medime_app/core/network/socket_service.dart';
import 'package:medime_app/presentation/pages/shell/app_shell.dart';

// Fake SocketService: captures connect/on/off/disconnect calls without
// platform channels or a live server.
class _FakeSocketService extends SocketService {
  _FakeSocketService()
      : super(
          tokenProvider: () async => 'test-token',
          serverUrl: 'http://127.0.0.1:19876',
        );

  bool connectCalled = false;
  bool disconnectCalled = false;
  final Map<String, Function(dynamic)> handlers = {};

  @override
  Future<void> connect() async {
    connectCalled = true;
  }

  @override
  void on(String event, Function(dynamic) handler) {
    handlers[event] = handler;
  }

  @override
  void off(String event) {
    handlers.remove(event);
  }

  @override
  void disconnect() {
    disconnectCalled = true;
    handlers.clear();
  }
}

GoRouter _makeRouter() => GoRouter(
      initialLocation: '/',
      routes: [
        ShellRoute(
          builder: (_, __, child) => AppShell(child: child),
          routes: [
            GoRoute(
                path: '/',
                builder: (_, __) => const Scaffold(body: SizedBox())),
            GoRoute(
                path: '/schedule',
                builder: (_, __) => const Scaffold(body: SizedBox())),
            GoRoute(
                path: '/medications',
                builder: (_, __) => const Scaffold(body: SizedBox())),
            GoRoute(
                path: '/profile',
                builder: (_, __) => const Scaffold(body: SizedBox())),
            GoRoute(
                path: '/appointments',
                builder: (_, __) => const Scaffold(body: SizedBox())),
            GoRoute(
                path: '/lab-results',
                builder: (_, __) => const Scaffold(body: SizedBox())),
          ],
        ),
      ],
    );

Widget _wrapApp() => MaterialApp.router(routerConfig: _makeRouter());

void main() {
  late _FakeSocketService fakeSocket;

  setUp(() {
    fakeSocket = _FakeSocketService();
    GetIt.I.registerSingleton<SocketService>(fakeSocket);
  });

  tearDown(() async {
    await GetIt.I.reset();
  });

  group('AppShell — Socket.IO event wiring', () {
    testWidgets('calls connect() on init', (tester) async {
      await tester.pumpWidget(_wrapApp());
      await tester.pump();
      expect(fakeSocket.connectCalled, isTrue);
    });

    testWidgets('registers appointment_completed handler', (tester) async {
      await tester.pumpWidget(_wrapApp());
      await tester.pump();
      expect(fakeSocket.handlers.containsKey('appointment_completed'), isTrue);
    });

    testWidgets('registers referral_result_ready handler', (tester) async {
      await tester.pumpWidget(_wrapApp());
      await tester.pump();
      expect(fakeSocket.handlers.containsKey('referral_result_ready'), isTrue);
    });

    testWidgets(
        'appointment_completed shows visit-complete snackbar with View action',
        (tester) async {
      await tester.pumpWidget(_wrapApp());
      await tester.pump();

      fakeSocket.handlers['appointment_completed']?.call({});
      await tester.pump();

      expect(find.textContaining('visit is complete'), findsOneWidget);
      expect(find.text('View'), findsOneWidget);
    });

    testWidgets(
        'referral_result_ready shows lab-results snackbar with View action',
        (tester) async {
      await tester.pumpWidget(_wrapApp());
      await tester.pump();

      fakeSocket.handlers['referral_result_ready']?.call({});
      await tester.pump();

      expect(find.textContaining('Lab results'), findsOneWidget);
      expect(find.text('View'), findsOneWidget);
    });

    testWidgets('dispose unregisters both handlers', (tester) async {
      await tester.pumpWidget(_wrapApp());
      await tester.pump();

      expect(fakeSocket.handlers.containsKey('appointment_completed'), isTrue);
      expect(fakeSocket.handlers.containsKey('referral_result_ready'), isTrue);

      // Replacing with a plain widget triggers dispose on AppShell.
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump();

      expect(fakeSocket.disconnectCalled, isTrue);
      expect(fakeSocket.handlers.containsKey('appointment_completed'), isFalse);
      expect(fakeSocket.handlers.containsKey('referral_result_ready'), isFalse);
    });
  });
}
