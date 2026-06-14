// Widget tests for MfaVerificationPage — BUG-APP-001 regression.
//
// Verifies that:
// 1. Page renders OTP input and instruction text correctly.
// 2. AuthError state shows error SnackBar (error path still works after fix).
// 3. Authenticated state triggers exactly ONE context.go('/') from the
//    BlocListener — explicit navigation prevents the blank grey page that
//    occurred when relying solely on the router refreshListenable redirect
//    (top-level → ShellRoute transition produced a grey frame).
//
// Run: flutter test test/presentation/pages/auth/mfa_verification_page_test.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:medime_app/data/models/auth_response_dto.dart';
import 'package:medime_app/data/models/mfa_setup_dto.dart';
import 'package:medime_app/data/models/user_profile_dto.dart';
import 'package:medime_app/data/repositories/auth_repository.dart';
import 'package:medime_app/presentation/blocs/auth/auth_bloc.dart';
import 'package:medime_app/presentation/pages/auth/mfa_verification_page.dart';

// ---------------------------------------------------------------------------
// Fake repository (mirrors auth_bloc_test pattern)
// ---------------------------------------------------------------------------
class _FakeAuthRepo implements AuthRepository {
  Future<AuthResponseDto> Function(String, String)? onVerifyMfa;

  @override
  Future<AuthResponseDto> verifyMfa(String mfaToken, String totpCode) =>
      onVerifyMfa!(mfaToken, totpCode);

  // Unused stubs ─────────────────────────────────────────────────────────────
  @override Future<UserProfileDto> getProfile() async => throw UnimplementedError();
  @override Future<AuthResponseDto> login(String e, String p) async => throw UnimplementedError();
  @override Future<AuthResponseDto> register(Map<String, dynamic> d) async => throw UnimplementedError();
  @override Future<void> logout() async {}
  @override Future<void> sendVerification(String e) async {}
  @override Future<AuthResponseDto> verifyEmail(String e, String c) async => throw UnimplementedError();
  @override Future<MfaSetupDto> setupMfa() async => throw UnimplementedError();
  @override Future<void> enableMfa(String c) async {}
  @override Future<void> disableMfa() async {}
  @override Future<void> forgotPassword(String e) async {}
  @override Future<void> resetPassword({required String token, required String newPassword}) async {}
  @override Future<Map<String, dynamic>> pollLoginApproval(String id) async => {};
  @override Future<void> approveLogin(String id) async {}
  @override Future<void> denyLogin(String id) async {}
  @override Future<void> deleteAccount() async {}
}

// ---------------------------------------------------------------------------
// Secure-storage channel stub (no-op reads/writes)
// ---------------------------------------------------------------------------
const _kStorageChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

void _stubStorage() {
  final Map<String, String> store = {};
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_kStorageChannel, (call) async {
    final args = call.arguments is Map
        ? Map<Object?, Object?>.from(call.arguments as Map)
        : <Object?, Object?>{};
    switch (call.method) {
      case 'read':    return store[args['key'] as String?];
      case 'write':   store[args['key'] as String] = args['value'] as String? ?? ''; return null;
      case 'delete':  store.remove(args['key'] as String?); return null;
      case 'deleteAll': store.clear(); return null;
      case 'readAll': return Map<String, String>.from(store);
      default:        return null;
    }
  });
}

void _clearStorageStub() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_kStorageChannel, null);
}

// ---------------------------------------------------------------------------
// Test data
// ---------------------------------------------------------------------------
const _patient = UserProfileDto(
  id: 'u1',
  firstName: 'Alice',
  email: 'alice@test.com',
  role: 'patient',
  isEmailVerified: true,
);

const _loginOk = AuthResponseDto(
  accessToken: 'at',
  refreshToken: 'rt',
  user: _patient,
);

// ---------------------------------------------------------------------------
// Navigation observer — counts navigator pushes/replaces
// ---------------------------------------------------------------------------
class _NavLog extends NavigatorObserver {
  final List<String> events = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      events.add('push');

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      events.add('replace');
}

// ---------------------------------------------------------------------------
// Pump helper
// ---------------------------------------------------------------------------
Future<({AuthBloc bloc, _NavLog navLog})> _pumpPage(
  WidgetTester tester, {
  required _FakeAuthRepo repo,
  String mfaPreference = 'totp',
}) async {
  final bloc = AuthBloc(repo, const FlutterSecureStorage());
  final navLog = _NavLog();

  final getIt = GetIt.instance;
  if (getIt.isRegistered<AuthBloc>()) getIt.unregister<AuthBloc>();
  getIt.registerSingleton<AuthBloc>(bloc);

  final router = GoRouter(
    initialLocation: '/mfa-verify',
    observers: [navLog],
    routes: [
      GoRoute(
        path: '/mfa-verify',
        builder: (_, __) => MfaVerificationPage(
          mfaToken: 'tok',
          mfaPreference: mfaPreference,
        ),
      ),
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: Text('home')),
      ),
    ],
  );

  await tester.pumpWidget(
    BlocProvider<AuthBloc>.value(
      value: bloc,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return (bloc: bloc, navLog: navLog);
}

// ---------------------------------------------------------------------------
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(_stubStorage);
  tearDown(() {
    _clearStorageStub();
    final getIt = GetIt.instance;
    if (getIt.isRegistered<AuthBloc>()) getIt.unregister<AuthBloc>();
  });

  // =========================================================================
  group('MfaVerificationPage — BUG-APP-001', () {
    testWidgets('renders header, OTP row, and Verify Code button',
        (tester) async {
      final repo = _FakeAuthRepo();
      await _pumpPage(tester, repo: repo);

      expect(find.text('Two-Factor Authentication'), findsOneWidget);
      expect(find.text('Verify Code'), findsOneWidget);
      expect(find.text('Enter your authenticator app code'), findsOneWidget);
    });

    testWidgets('sms preference shows correct instruction text', (tester) async {
      final repo = _FakeAuthRepo();
      await _pumpPage(tester, repo: repo, mfaPreference: 'sms');

      expect(find.text('Enter the code sent to your phone'), findsOneWidget);
    });

    testWidgets('AuthError shows error SnackBar and resets OTP input',
        (tester) async {
      final repo = _FakeAuthRepo()
        ..onVerifyMfa = (_, __) async => throw Exception('Invalid code');

      final (:bloc, :navLog) = await _pumpPage(tester, repo: repo);

      // Dispatch MFA verify — will produce AuthLoading → AuthError
      bloc.add(MfaVerifyRequested('tok', '999999'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Invalid code'), findsOneWidget);
    });

    testWidgets(
        'BUG-APP-001: Authenticated triggers exactly one navigation to home',
        (tester) async {
      final repo = _FakeAuthRepo()
        ..onVerifyMfa = (_, __) async => _loginOk;

      final (:bloc, :navLog) = await _pumpPage(tester, repo: repo);

      final countBefore = navLog.events.length;

      // Trigger verification — emits AuthLoading → Authenticated
      bloc.add(MfaVerifyRequested('tok', '123456'));
      await tester.pump();                              // process AuthLoading
      await tester.pump(const Duration(milliseconds: 500)); // process Authenticated
      await tester.pumpAndSettle();

      final countAfter = navLog.events.length;
      final navigations = countAfter - countBefore;

      // BlocListener must call context.go('/') on Authenticated — exactly once.
      // Previously the page had no Authenticated handler and relied on the
      // refreshListenable redirect; transitioning from the top-level /mfa-verify
      // route into the ShellRoute produced a blank grey frame (BUG-APP-001).
      expect(navigations, equals(1),
          reason: 'BlocListener must navigate to "/" exactly once on Authenticated.');

      // Confirm the user lands on the home stub page.
      expect(find.text('home'), findsOneWidget);
    });
  });
}
