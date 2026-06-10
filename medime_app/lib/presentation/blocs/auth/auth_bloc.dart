import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/fcm_service.dart';
import '../../../core/utils/error_parser.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/models/user_profile_dto.dart';

// ── Events ────────────────────────────────────────────────────────────────────
abstract class AuthEvent {}

class CheckAuthStatus extends AuthEvent {}

class LoginRequested extends AuthEvent {
  final String email;
  final String password;
  LoginRequested(this.email, this.password);
}

class RegisterRequested extends AuthEvent {
  final Map<String, dynamic> data;
  RegisterRequested(this.data);
}

class VerifyEmailRequested extends AuthEvent {
  final String email;
  final String code;
  VerifyEmailRequested(this.email, this.code);
}

class ResendVerificationRequested extends AuthEvent {
  final String email;
  ResendVerificationRequested(this.email);
}

class MfaVerifyRequested extends AuthEvent {
  final String mfaToken;
  final String code;
  MfaVerifyRequested(this.mfaToken, this.code);
}

/// Fired by the waiting screen once the other device approves the sign-in.
/// Carries the tokens + user the approval endpoint returned, so the normal
/// auth-success path (store tokens → emit Authenticated) is reused.
class LoginApprovalGranted extends AuthEvent {
  final String accessToken;
  final String refreshToken;
  final UserProfileDto user;
  LoginApprovalGranted({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
  });
}

class SetupMfaRequested extends AuthEvent {}

class EnableMfaRequested extends AuthEvent {
  final String totpCode;
  EnableMfaRequested(this.totpCode);
}

class DisableMfaRequested extends AuthEvent {}

class LogoutRequested extends AuthEvent {}

class DeleteAccountRequested extends AuthEvent {}

// ── States ────────────────────────────────────────────────────────────────────
abstract class AuthState {}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class Authenticated extends AuthState {
  final UserProfileDto user;
  Authenticated(this.user);
}

class Unauthenticated extends AuthState {}

class AuthError extends AuthState {
  final String message;
  AuthError(this.message);
}

class EmailVerificationRequired extends AuthState {
  final String email;
  EmailVerificationRequired(this.email);
}

class MfaRequired extends AuthState {
  final String mfaToken;
  final String mfaPreference;
  MfaRequired({required this.mfaToken, required this.mfaPreference});
}

/// MFA passed but this is a new device — an existing device must approve.
/// The waiting screen polls the approval endpoint using [approvalId].
class LoginApprovalRequired extends AuthState {
  final String approvalId;
  LoginApprovalRequired(this.approvalId);
}

class MfaSetupReady extends AuthState {
  final String qrCodeDataUrl;
  final String manualEntryKey;
  MfaSetupReady({required this.qrCodeDataUrl, required this.manualEntryKey});
}

class MfaEnabled extends AuthState {}

class MfaDisabled extends AuthState {}

class AccountDeleted extends AuthState {}

// ── BLoC ──────────────────────────────────────────────────────────────────────
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _repo;
  final FlutterSecureStorage _storage;
  final ApiClient? _apiClient;

  // Storage/apiClient are optional positionals so production callers use
  // AuthBloc(repo) while tests inject a mock-backed FlutterSecureStorage
  // and (optionally) a test ApiClient.
  AuthBloc(this._repo, [FlutterSecureStorage? storage, ApiClient? apiClient])
      : _storage = storage ?? const FlutterSecureStorage(),
        _apiClient = apiClient,
        super(AuthInitial()) {
    on<CheckAuthStatus>(_onCheckAuthStatus);
    on<LoginRequested>(_onLoginRequested);
    on<RegisterRequested>(_onRegisterRequested);
    on<VerifyEmailRequested>(_onVerifyEmailRequested);
    on<ResendVerificationRequested>(_onResendVerification);
    on<MfaVerifyRequested>(_onMfaVerifyRequested);
    on<LoginApprovalGranted>(_onLoginApprovalGranted);
    on<SetupMfaRequested>(_onSetupMfaRequested);
    on<EnableMfaRequested>(_onEnableMfaRequested);
    on<DisableMfaRequested>(_onDisableMfaRequested);
    on<LogoutRequested>(_onLogoutRequested);
    on<DeleteAccountRequested>(_onDeleteAccountRequested);
  }

  /// Fire-and-forget FCM token registration after a successful auth event.
  /// FcmService.initialize only registers at app start — which 401s on a
  /// logged-out cold start, so every login must re-register (approval pushes
  /// are lost otherwise).
  void _registerFcm() {
    try {
      final api = _apiClient ??
          (GetIt.instance.isRegistered<ApiClient>()
              ? GetIt.instance<ApiClient>()
              : null);
      if (api != null) FcmService.registerToken(api);
    } catch (e) {
      debugPrint('FCM token registration skipped: $e');
    }
  }

  Future<void> _onCheckAuthStatus(
      CheckAuthStatus event, Emitter<AuthState> emit) async {
    final token = await _storage.read(key: 'access_token');
    if (token == null) {
      emit(Unauthenticated());
      return;
    }
    // Proactively refresh the session so a stale access token after a
    // force-close or phone reboot doesn't depend on the 401-retry path.
    // Network failures are non-fatal — getProfile's offline handling below
    // keeps the user signed in with a stub profile.
    final refreshToken = await _storage.read(key: 'refresh_token');
    if (refreshToken != null) {
      try {
        final api = _apiClient ??
            (GetIt.instance.isRegistered<ApiClient>()
                ? GetIt.instance<ApiClient>()
                : null);
        await api?.refreshSession();
      } catch (e) {
        debugPrint('Proactive token refresh failed (continuing offline): $e');
      }
    }
    try {
      final profile = await _repo.getProfile();
      if (profile.role != 'patient') {
        await _storage.deleteAll();
        emit(Unauthenticated());
        return;
      }
      if (profile.isEmailVerified == false) {
        emit(EmailVerificationRequired(profile.email ?? ''));
        return;
      }
      // Every auth entry point funnels through CheckAuthStatus (login page and
      // MFA page dispatch it after storing tokens), so this is the one reliable
      // place to (re-)register the FCM token post-login.
      _registerFcm();
      emit(Authenticated(profile));
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _storage.deleteAll();
        emit(Unauthenticated());
      } else if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.connectionError) {
        // Genuine offline/timeout — use stub so app still opens
        emit(Authenticated(const UserProfileDto(firstName: 'User')));
      } else {
        emit(Unauthenticated());
      }
    } catch (_) {
      // Non-Dio exceptions (e.g. parse errors) are not offline conditions
      emit(Unauthenticated());
    }
  }

  Future<void> _onLoginRequested(
      LoginRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final response = await _repo.login(event.email, event.password);

      if (response.requiresEmailVerification == true) {
        emit(EmailVerificationRequired(response.email ?? event.email));
        return;
      }
      if (response.requiresMfa == true) {
        emit(MfaRequired(
          mfaToken: response.mfaToken ?? '',
          mfaPreference: response.mfaPreference ?? 'totp',
        ));
        return;
      }

      final user = response.user;
      if (user == null) {
        emit(AuthError('Login failed: no user in response.'));
        return;
      }
      if (user.role != 'patient') {
        emit(AuthError('Access denied: patients only.'));
        return;
      }

      await _storage.write(key: 'access_token', value: response.accessToken);
      await _storage.write(key: 'refresh_token', value: response.refreshToken);
      _registerFcm();
      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  Future<void> _onRegisterRequested(
      RegisterRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final response = await _repo.register(event.data);
      if (response.requiresEmailVerification == true) {
        emit(EmailVerificationRequired(response.email ?? ''));
        return;
      }
      final user = response.user;
      if (user == null) {
        emit(AuthError('Registration failed.'));
        return;
      }
      await _storage.write(key: 'access_token', value: response.accessToken);
      await _storage.write(key: 'refresh_token', value: response.refreshToken);
      _registerFcm();
      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  Future<void> _onVerifyEmailRequested(
      VerifyEmailRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final response = await _repo.verifyEmail(event.email, event.code);
      final user = response.user;
      if (user == null) {
        emit(AuthError('Verification failed.'));
        return;
      }
      await _storage.write(key: 'access_token', value: response.accessToken);
      await _storage.write(key: 'refresh_token', value: response.refreshToken);
      _registerFcm();
      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  Future<void> _onResendVerification(
      ResendVerificationRequested event, Emitter<AuthState> emit) async {
    try {
      await _repo.sendVerification(event.email);
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  Future<void> _onMfaVerifyRequested(
      MfaVerifyRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final response = await _repo.verifyMfa(event.mfaToken, event.code);

      // New device: do NOT treat as logged-in. Route to the waiting screen,
      // which polls the approval endpoint until an existing device approves.
      if (response.requiresApproval == true) {
        emit(LoginApprovalRequired(response.approvalId ?? ''));
        return;
      }

      final user = response.user;
      if (user == null) {
        emit(AuthError('MFA verification failed.'));
        return;
      }
      await _storage.write(key: 'access_token', value: response.accessToken);
      await _storage.write(key: 'refresh_token', value: response.refreshToken);
      _registerFcm();
      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  Future<void> _onLoginApprovalGranted(
      LoginApprovalGranted event, Emitter<AuthState> emit) async {
    await _storage.write(key: 'access_token', value: event.accessToken);
    await _storage.write(key: 'refresh_token', value: event.refreshToken);
    _registerFcm();
    emit(Authenticated(event.user));
  }

  Future<void> _onSetupMfaRequested(
      SetupMfaRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final setup = await _repo.setupMfa();
      emit(MfaSetupReady(
          qrCodeDataUrl: setup.qrCodeDataUrl,
          manualEntryKey: setup.manualEntryKey));
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  Future<void> _onEnableMfaRequested(
      EnableMfaRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await _repo.enableMfa(event.totpCode);
      emit(MfaEnabled());
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  Future<void> _onDisableMfaRequested(
      DisableMfaRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await _repo.disableMfa();
      emit(MfaDisabled());
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  Future<void> _onLogoutRequested(
      LogoutRequested event, Emitter<AuthState> emit) async {
    try {
      await _repo.logout();
    } catch (_) {}
    await _storage.deleteAll();
    emit(Unauthenticated());
  }

  Future<void> _onDeleteAccountRequested(
      DeleteAccountRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await _repo.deleteAccount();
      await _storage.deleteAll();
      emit(AccountDeleted());
      emit(Unauthenticated());
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }
}
