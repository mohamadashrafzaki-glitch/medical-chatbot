import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/data/models/auth_response_dto.dart';
import 'package:medime_app/data/models/mfa_setup_dto.dart';
import 'package:medime_app/data/models/user_profile_dto.dart';
import 'package:medime_app/data/repositories/auth_repository.dart';
import 'package:medime_app/presentation/blocs/auth/auth_bloc.dart';

// ---------------------------------------------------------------------------
// Fake repository
// ---------------------------------------------------------------------------
class _FakeAuthRepository implements AuthRepository {
  Future<UserProfileDto> Function()? onGetProfile;
  Future<AuthResponseDto> Function(String, String)? onLogin;
  Future<AuthResponseDto> Function(Map<String, dynamic>)? onRegister;
  Future<void> Function()? onLogout;
  Future<void> Function(String)? onSendVerification;
  Future<AuthResponseDto> Function(String, String)? onVerifyEmail;
  Future<MfaSetupDto> Function()? onSetupMfa;
  Future<void> Function(String)? onEnableMfa;
  Future<AuthResponseDto> Function(String, String)? onVerifyMfa;
  Future<void> Function()? onDisableMfa;

  @override
  Future<UserProfileDto> getProfile() => onGetProfile!();
  @override
  Future<AuthResponseDto> login(String email, String password) =>
      onLogin!(email, password);
  @override
  Future<AuthResponseDto> register(Map<String, dynamic> data) =>
      onRegister!(data);
  @override
  Future<void> logout() =>
      onLogout != null ? onLogout!() : Future.value();
  @override
  Future<void> sendVerification(String email) =>
      onSendVerification != null ? onSendVerification!(email) : Future.value();
  @override
  Future<AuthResponseDto> verifyEmail(String email, String code) =>
      onVerifyEmail!(email, code);
  @override
  Future<MfaSetupDto> setupMfa() => onSetupMfa!();
  @override
  Future<void> enableMfa(String totpCode) => onEnableMfa!(totpCode);
  @override
  Future<AuthResponseDto> verifyMfa(String mfaToken, String totpCode) =>
      onVerifyMfa!(mfaToken, totpCode);
  @override
  Future<void> disableMfa() => onDisableMfa!();
  @override
  Future<Map<String, dynamic>> pollLoginApproval(String id) => Future.value({});
  @override
  Future<void> approveLogin(String id) => Future.value();
  @override
  Future<void> denyLogin(String id) => Future.value();
  @override
  Future<void> forgotPassword(String email) => Future.value();
  @override
  Future<void> resetPassword({
    required String token,
    required String newPassword,
  }) =>
      Future.value();
  @override
  Future<void> deleteAccount() => Future.value();
}

// ---------------------------------------------------------------------------
// Secure-storage channel mock
// ---------------------------------------------------------------------------
const _kChannel =
    MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
Map<String, String> _store = {};

void _setupStorage([Map<String, String>? init]) {
  _store = Map<String, String>.from(init ?? {});
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_kChannel, (call) async {
    final args = call.arguments is Map
        ? Map<Object?, Object?>.from(call.arguments as Map)
        : <Object?, Object?>{};
    switch (call.method) {
      case 'read':
        return _store[args['key'] as String?];
      case 'write':
        _store[args['key'] as String] = args['value'] as String? ?? '';
        return null;
      case 'delete':
        _store.remove(args['key'] as String?);
        return null;
      case 'deleteAll':
        _store.clear();
        return null;
      case 'readAll':
        return Map<String, String>.from(_store);
      default:
        return null;
    }
  });
}

// ---------------------------------------------------------------------------
// DioException factory
// ---------------------------------------------------------------------------
DioException _dioError(Map<String, dynamic> data, int status) {
  final opts = RequestOptions(path: '/');
  return DioException(
    requestOptions: opts,
    response:
        Response(requestOptions: opts, statusCode: status, data: data),
    type: DioExceptionType.badResponse,
  );
}

// ---------------------------------------------------------------------------
// Emit helper: collect states from one event then close bloc
// ---------------------------------------------------------------------------
Future<List<AuthState>> _emit(
  AuthBloc bloc,
  AuthEvent event, {
  Duration timeout = const Duration(seconds: 2),
}) async {
  final states = <AuthState>[];
  final sub = bloc.stream.listen(states.add);
  bloc.add(event);
  await Future<void>.delayed(timeout);
  await sub.cancel();
  await bloc.close();
  return states;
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
const _patientUnverified = UserProfileDto(
  id: 'u2',
  email: 'unv@test.com',
  role: 'patient',
  isEmailVerified: false,
);
const _doctor = UserProfileDto(id: 'u3', role: 'doctor', isEmailVerified: true);
const _loginOk = AuthResponseDto(
  accessToken: 'at',
  refreshToken: 'rt',
  user: _patient,
);
const _emailVerifRequired =
    AuthResponseDto(requiresEmailVerification: true, email: 'unv@test.com');
const _mfaRequired = AuthResponseDto(
  requiresMfa: true,
  mfaToken: 'mfatok',
  mfaPreference: 'totp',
);
const _mfaSetup =
    MfaSetupDto(qrCodeDataUrl: 'data:img', manualEntryKey: 'KEY');

// ===========================================================================
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeAuthRepository repo;

  setUp(() {
    repo = _FakeAuthRepository();
    _setupStorage();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_kChannel, null);
  });

  // =========================================================================
  group('CheckAuthStatus', () {
    test('no stored token → Unauthenticated', () async {
      final states = await _emit(AuthBloc(repo, const FlutterSecureStorage()), CheckAuthStatus());
      expect(states, [isA<Unauthenticated>()]);
    });

    test('token + patient + verified → Authenticated', () async {
      _setupStorage({'access_token': 'tok'});
      repo.onGetProfile = () async => _patient;
      final states = await _emit(AuthBloc(repo, const FlutterSecureStorage()), CheckAuthStatus());
      expect(states, [isA<Authenticated>()]);
      expect((states.first as Authenticated).user.role, 'patient');
    });

    test('token + non-patient role → Unauthenticated', () async {
      _setupStorage({'access_token': 'tok'});
      repo.onGetProfile = () async => _doctor;
      final states = await _emit(AuthBloc(repo, const FlutterSecureStorage()), CheckAuthStatus());
      expect(states, [isA<Unauthenticated>()]);
      expect(_store.containsKey('access_token'), isFalse);
    });

    test('token + unverified email → EmailVerificationRequired', () async {
      _setupStorage({'access_token': 'tok'});
      repo.onGetProfile = () async => _patientUnverified;
      final states = await _emit(AuthBloc(repo, const FlutterSecureStorage()), CheckAuthStatus());
      expect(states, [isA<EmailVerificationRequired>()]);
      expect(
          (states.first as EmailVerificationRequired).email, 'unv@test.com');
    });

    test('token + session-expired 401 → Unauthenticated', () async {
      _setupStorage({'access_token': 'tok'});
      repo.onGetProfile =
          () async => throw _dioError({'error': 'token expired'}, 401);
      final states = await _emit(AuthBloc(repo, const FlutterSecureStorage()), CheckAuthStatus());
      expect(states, [isA<Unauthenticated>()]);
    });

    test('token + offline (connection error) → Authenticated fallback', () async {
      _setupStorage({'access_token': 'tok'});
      // Genuine offline conditions surface as a DioException with a transport
      // error type; the bloc keeps the user signed in with a stub profile so
      // the app still opens. Non-Dio errors (e.g. parse failures) do NOT take
      // this path — they fall through to Unauthenticated.
      repo.onGetProfile = () async => throw DioException(
            requestOptions: RequestOptions(path: '/users/profile'),
            type: DioExceptionType.connectionError,
          );
      final states = await _emit(AuthBloc(repo, const FlutterSecureStorage()), CheckAuthStatus());
      expect(states, [isA<Authenticated>()]);
      expect((states.first as Authenticated).user.firstName, 'User');
    });

    test('token + non-Dio error → Unauthenticated', () async {
      _setupStorage({'access_token': 'tok'});
      repo.onGetProfile = () async => throw Exception('parse blip');
      final states = await _emit(AuthBloc(repo, const FlutterSecureStorage()), CheckAuthStatus());
      expect(states, [isA<Unauthenticated>()]);
    });
  });

  // =========================================================================
  group('LoginRequested', () {
    test('success → AuthLoading, Authenticated', () async {
      repo.onLogin = (_, __) async => _loginOk;
      final states =
          await _emit(AuthBloc(repo, const FlutterSecureStorage()), LoginRequested('alice@test.com', 'pw'));
      expect(states, [isA<AuthLoading>(), isA<Authenticated>()]);
    });

    test('email verification required → AuthLoading, EmailVerificationRequired',
        () async {
      repo.onLogin = (_, __) async => _emailVerifRequired;
      final states =
          await _emit(AuthBloc(repo, const FlutterSecureStorage()), LoginRequested('unv@test.com', 'pw'));
      expect(states, [isA<AuthLoading>(), isA<EmailVerificationRequired>()]);
    });

    test('MFA required → AuthLoading, MfaRequired', () async {
      repo.onLogin = (_, __) async => _mfaRequired;
      final states =
          await _emit(AuthBloc(repo, const FlutterSecureStorage()), LoginRequested('a@b.com', 'pw'));
      expect(states, [isA<AuthLoading>(), isA<MfaRequired>()]);
      final mfa = states.last as MfaRequired;
      expect(mfa.mfaToken, 'mfatok');
      expect(mfa.mfaPreference, 'totp');
    });

    test('null user in response → AuthLoading, AuthError', () async {
      repo.onLogin = (_, __) async => const AuthResponseDto();
      final states =
          await _emit(AuthBloc(repo, const FlutterSecureStorage()), LoginRequested('a@b.com', 'pw'));
      expect(states, [isA<AuthLoading>(), isA<AuthError>()]);
    });

    test('non-patient role → AuthLoading, AuthError', () async {
      repo.onLogin = (_, __) async => const AuthResponseDto(
            accessToken: 'at',
            refreshToken: 'rt',
            user: _doctor,
          );
      final states =
          await _emit(AuthBloc(repo, const FlutterSecureStorage()), LoginRequested('doc@b.com', 'pw'));
      expect(states, [isA<AuthLoading>(), isA<AuthError>()]);
      expect(
          (states.last as AuthError).message, contains('patients only'));
    });

    test('exception → AuthLoading, AuthError', () async {
      repo.onLogin = (_, __) async => throw Exception('server down');
      final states =
          await _emit(AuthBloc(repo, const FlutterSecureStorage()), LoginRequested('a@b.com', 'pw'));
      expect(states, [isA<AuthLoading>(), isA<AuthError>()]);
    });
  });

  // =========================================================================
  group('RegisterRequested', () {
    test('success → AuthLoading, Authenticated', () async {
      repo.onRegister = (_) async => _loginOk;
      final states = await _emit(
          AuthBloc(repo, const FlutterSecureStorage()), RegisterRequested({'email': 'new@test.com'}));
      expect(states, [isA<AuthLoading>(), isA<Authenticated>()]);
    });

    test('email verification required → AuthLoading, EmailVerificationRequired',
        () async {
      repo.onRegister = (_) async => _emailVerifRequired;
      final states = await _emit(
          AuthBloc(repo, const FlutterSecureStorage()), RegisterRequested({'email': 'u@test.com'}));
      expect(states, [isA<AuthLoading>(), isA<EmailVerificationRequired>()]);
    });

    test('exception → AuthLoading, AuthError', () async {
      repo.onRegister = (_) async => throw Exception('bad data');
      final states = await _emit(
          AuthBloc(repo, const FlutterSecureStorage()), RegisterRequested({'email': 'x@test.com'}));
      expect(states, [isA<AuthLoading>(), isA<AuthError>()]);
    });
  });

  // =========================================================================
  group('LogoutRequested', () {
    test('clears storage, emits Unauthenticated', () async {
      _setupStorage({'access_token': 'at', 'refresh_token': 'rt'});
      repo.onLogout = () async {};
      final states = await _emit(AuthBloc(repo, const FlutterSecureStorage()), LogoutRequested());
      expect(states, [isA<Unauthenticated>()]);
      expect(_store, isEmpty);
    });
  });

  // =========================================================================
  group('VerifyEmailRequested', () {
    test('success → AuthLoading, Authenticated', () async {
      repo.onVerifyEmail = (_, __) async => _loginOk;
      final states = await _emit(
          AuthBloc(repo, const FlutterSecureStorage()), VerifyEmailRequested('a@test.com', '123456'));
      expect(states, [isA<AuthLoading>(), isA<Authenticated>()]);
    });

    test('null user → AuthLoading, AuthError', () async {
      repo.onVerifyEmail =
          (_, __) async => const AuthResponseDto(accessToken: 'at');
      final states = await _emit(
          AuthBloc(repo, const FlutterSecureStorage()), VerifyEmailRequested('a@test.com', '000'));
      expect(states, [isA<AuthLoading>(), isA<AuthError>()]);
    });

    test('exception → AuthLoading, AuthError', () async {
      repo.onVerifyEmail =
          (_, __) async => throw Exception('invalid code');
      final states = await _emit(
          AuthBloc(repo, const FlutterSecureStorage()), VerifyEmailRequested('a@test.com', 'xxx'));
      expect(states, [isA<AuthLoading>(), isA<AuthError>()]);
    });
  });

  // =========================================================================
  group('ResendVerificationRequested', () {
    test('fire-and-forget — no state change', () async {
      repo.onSendVerification = (_) async {};
      final states = await _emit(
          AuthBloc(repo, const FlutterSecureStorage()), ResendVerificationRequested('a@test.com'));
      expect(states, isEmpty);
    });
  });

  // =========================================================================
  group('MfaVerifyRequested', () {
    test('success → AuthLoading, Authenticated', () async {
      repo.onVerifyMfa = (_, __) async => _loginOk;
      final states =
          await _emit(AuthBloc(repo, const FlutterSecureStorage()), MfaVerifyRequested('mfatok', '123456'));
      expect(states, [isA<AuthLoading>(), isA<Authenticated>()]);
    });

    test('null user → AuthLoading, AuthError', () async {
      repo.onVerifyMfa = (_, __) async => const AuthResponseDto();
      final states =
          await _emit(AuthBloc(repo, const FlutterSecureStorage()), MfaVerifyRequested('tok', '000'));
      expect(states, [isA<AuthLoading>(), isA<AuthError>()]);
    });

    test('exception → AuthLoading, AuthError', () async {
      repo.onVerifyMfa = (_, __) async => throw Exception('bad code');
      final states =
          await _emit(AuthBloc(repo, const FlutterSecureStorage()), MfaVerifyRequested('tok', 'xxx'));
      expect(states, [isA<AuthLoading>(), isA<AuthError>()]);
    });

    test('new device requiresApproval → AuthLoading, LoginApprovalRequired',
        () async {
      repo.onVerifyMfa = (_, __) async => const AuthResponseDto(
            requiresApproval: true,
            approvalId: 'appr-123',
          );
      final states =
          await _emit(AuthBloc(repo, const FlutterSecureStorage()), MfaVerifyRequested('tok', '123456'));
      expect(states, [isA<AuthLoading>(), isA<LoginApprovalRequired>()]);
      expect((states.last as LoginApprovalRequired).approvalId, 'appr-123');
    });
  });

  // =========================================================================
  group('LoginApprovalGranted', () {
    test('stores tokens and emits Authenticated', () async {
      final states = await _emit(
        AuthBloc(repo, const FlutterSecureStorage()),
        LoginApprovalGranted(
          accessToken: 'at-approved',
          refreshToken: 'rt-approved',
          user: _patient,
        ),
      );
      expect(states, [isA<Authenticated>()]);
      expect((states.first as Authenticated).user.role, 'patient');
      expect(_store['access_token'], 'at-approved');
      expect(_store['refresh_token'], 'rt-approved');
    });
  });

  // =========================================================================
  group('SetupMfaRequested', () {
    test('success → AuthLoading, MfaSetupReady', () async {
      repo.onSetupMfa = () async => _mfaSetup;
      final states = await _emit(AuthBloc(repo, const FlutterSecureStorage()), SetupMfaRequested());
      expect(states, [isA<AuthLoading>(), isA<MfaSetupReady>()]);
      expect((states.last as MfaSetupReady).manualEntryKey, 'KEY');
    });

    test('exception → AuthLoading, AuthError', () async {
      repo.onSetupMfa = () async => throw Exception('setup failed');
      final states = await _emit(AuthBloc(repo, const FlutterSecureStorage()), SetupMfaRequested());
      expect(states, [isA<AuthLoading>(), isA<AuthError>()]);
    });
  });

  // =========================================================================
  group('EnableMfaRequested', () {
    test('success → AuthLoading, MfaEnabled', () async {
      repo.onEnableMfa = (_) async {};
      final states =
          await _emit(AuthBloc(repo, const FlutterSecureStorage()), EnableMfaRequested('123456'));
      expect(states, [isA<AuthLoading>(), isA<MfaEnabled>()]);
    });

    test('exception → AuthLoading, AuthError', () async {
      repo.onEnableMfa = (_) async => throw Exception('wrong code');
      final states = await _emit(AuthBloc(repo, const FlutterSecureStorage()), EnableMfaRequested('xxx'));
      expect(states, [isA<AuthLoading>(), isA<AuthError>()]);
    });
  });

  // =========================================================================
  group('DisableMfaRequested', () {
    test('success → AuthLoading, MfaDisabled', () async {
      repo.onDisableMfa = () async {};
      final states = await _emit(AuthBloc(repo, const FlutterSecureStorage()), DisableMfaRequested());
      expect(states, [isA<AuthLoading>(), isA<MfaDisabled>()]);
    });

    test('exception → AuthLoading, AuthError', () async {
      repo.onDisableMfa = () async => throw Exception('fail');
      final states = await _emit(AuthBloc(repo, const FlutterSecureStorage()), DisableMfaRequested());
      expect(states, [isA<AuthLoading>(), isA<AuthError>()]);
    });
  });
}
