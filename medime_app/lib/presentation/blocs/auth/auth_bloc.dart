import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import '../../../core/auth/jwt_inspector.dart';
import '../../../core/network/api_client.dart';
import '../../../core/offline/secure_store.dart';
import '../../../core/storage/token_storage.dart';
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

  /// True when the access token was expired at cold start but the refresh
  /// token was still valid. The user is shown the home screen immediately
  /// from cached data; the next API call will trigger the Dio interceptor's
  /// automatic 401 → refresh → retry path, so this flag is informational only.
  final bool pendingRefresh;

  Authenticated(this.user, {this.pendingRefresh = false});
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

  /// Connectivity subscription created when the user reaches the home screen
  /// in [pendingRefresh] mode. Cancelled on the first successful reconnect or
  /// on [LogoutRequested], whichever comes first.
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  AuthBloc(this._repo, [FlutterSecureStorage? storage, ApiClient? apiClient])
      : _storage = storage ?? tokenStorage,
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

  @override
  Future<void> close() {
    _connectivitySub?.cancel();
    return super.close();
  }

  // ── FCM ────────────────────────────────────────────────────────────────────

  void _registerFcm() {
    try {
      final api = _api;
      if (api != null) FcmService.registerToken(api);
    } catch (e) {
      debugPrint('FCM token registration skipped: $e');
    }
  }

  ApiClient? get _api =>
      _apiClient ??
      (GetIt.instance.isRegistered<ApiClient>()
          ? GetIt.instance<ApiClient>()
          : null);

  // ── CheckAuthStatus ────────────────────────────────────────────────────────

  Future<void> _onCheckAuthStatus(
    CheckAuthStatus event,
    Emitter<AuthState> emit,
  ) async {
    final accessToken = await _storage.read(key: 'access_token');

    // ── FAST PATH: valid JWT + cached profile → instant auth, no network ────
    if (accessToken != null && JwtInspector.isAlive(accessToken)) {
      final store  = await SecureStore.getInstance();
      final cached = await store.readProfile();
      if (cached != null) {
        _registerFcm();
        emit(Authenticated(cached));
        // Proactive token + profile refresh runs silently in the background.
        // Any 401 triggered by subsequent API calls is already handled by the
        // Dio 401-retry interceptor, so this is belt-and-suspenders only.
        _doProactiveRefresh();
        return;
      }
    }

    // ── STANDARD PATH: missing/expired JWT or no cached profile → network ───
    // A null or expired access token must NOT short-circuit to Login: attempt a
    // silent refresh first. Only a missing refresh token means truly logged out.
    final refreshToken = await _storage.read(key: 'refresh_token');
    if (refreshToken == null) {
      emit(Unauthenticated());
      return;
    }

    {
      try {
        await _api?.refreshSession();
      } on DioException catch (e) {
        if (_isOffline(e)) {
          // Offline and access token is expired — check if refresh is alive.
          if (JwtInspector.isAlive(refreshToken)) {
            final store  = await SecureStore.getInstance();
            final cached = await store.readProfile();
            if (cached != null) {
              _registerFcm();
              emit(Authenticated(cached, pendingRefresh: true));
              _watchConnectivity(refreshToken);
              return;
            }
          }
          // Refresh token also expired (or no cached profile) — fall through.
        }
        debugPrint('Proactive token refresh failed (continuing): $e');
      }
    }

    // Network is reachable (or at least not timed out) — fetch fresh profile.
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
      final store = await SecureStore.getInstance();
      await store.saveProfile(profile);
      _registerFcm();
      emit(Authenticated(profile));
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _storage.deleteAll();
        emit(Unauthenticated());
      } else if (_isOffline(e)) {
        // Last resort: offline with no usable tokens/cache.
        final store  = await SecureStore.getInstance();
        final cached = await store.readProfile();
        emit(Authenticated(
          cached ?? const UserProfileDto(firstName: 'User'),
          pendingRefresh: true,
        ));
      } else {
        emit(Unauthenticated());
      }
    } catch (_) {
      emit(Unauthenticated());
    }
  }

  // ── Background proactive refresh (no state emission) ──────────────────────

  void _doProactiveRefresh() {
    Future(() async {
      try {
        final api = _api;
        if (api == null) return;
        final refreshed = await api.refreshSession();
        if (!refreshed) return;
        final profile = await _repo.getProfile();
        if (profile.role == 'patient') {
          final store = await SecureStore.getInstance();
          await store.saveProfile(profile);
        }
      } catch (_) {
        // Non-fatal: the existing tokens are still valid for Dio's retry path.
      }
    });
  }

  // ── Connectivity watcher for pendingRefresh recovery ──────────────────────

  void _watchConnectivity(String refreshToken) {
    _connectivitySub?.cancel();
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((r) => r != ConnectivityResult.none)) {
        _connectivitySub?.cancel();
        _connectivitySub = null;
        // Re-run CheckAuthStatus now that we're online.
        // The standard path will refresh tokens and emit Authenticated with
        // fresh data, implicitly clearing pendingRefresh.
        add(CheckAuthStatus());
      }
    });
  }

  // ── Login ──────────────────────────────────────────────────────────────────

  Future<void> _onLoginRequested(
    LoginRequested event,
    Emitter<AuthState> emit,
  ) async {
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
      final store = await SecureStore.getInstance();
      await store.saveProfile(user);
      _registerFcm();
      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  // ── Register ───────────────────────────────────────────────────────────────

  Future<void> _onRegisterRequested(
    RegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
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
      final store = await SecureStore.getInstance();
      await store.saveProfile(user);
      _registerFcm();
      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  // ── Email verification ─────────────────────────────────────────────────────

  Future<void> _onVerifyEmailRequested(
    VerifyEmailRequested event,
    Emitter<AuthState> emit,
  ) async {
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
      final store = await SecureStore.getInstance();
      await store.saveProfile(user);
      _registerFcm();
      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  Future<void> _onResendVerification(
    ResendVerificationRequested event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await _repo.sendVerification(event.email);
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  // ── MFA ────────────────────────────────────────────────────────────────────

  Future<void> _onMfaVerifyRequested(
    MfaVerifyRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      final response = await _repo.verifyMfa(event.mfaToken, event.code);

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
      final store = await SecureStore.getInstance();
      await store.saveProfile(user);
      _registerFcm();
      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  Future<void> _onLoginApprovalGranted(
    LoginApprovalGranted event,
    Emitter<AuthState> emit,
  ) async {
    await _storage.write(key: 'access_token', value: event.accessToken);
    await _storage.write(key: 'refresh_token', value: event.refreshToken);
    final store = await SecureStore.getInstance();
    await store.saveProfile(event.user);
    _registerFcm();
    emit(Authenticated(event.user));
  }

  // ── MFA setup ─────────────────────────────────────────────────────────────

  Future<void> _onSetupMfaRequested(
    SetupMfaRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      final setup = await _repo.setupMfa();
      emit(MfaSetupReady(
        qrCodeDataUrl: setup.qrCodeDataUrl,
        manualEntryKey: setup.manualEntryKey,
      ));
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  Future<void> _onEnableMfaRequested(
    EnableMfaRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      await _repo.enableMfa(event.totpCode);
      emit(MfaEnabled());
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  Future<void> _onDisableMfaRequested(
    DisableMfaRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      await _repo.disableMfa();
      emit(MfaDisabled());
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  // ── Logout / delete ────────────────────────────────────────────────────────

  Future<void> _onLogoutRequested(
    LogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    _connectivitySub?.cancel();
    _connectivitySub = null;
    try {
      await _repo.logout();
    } catch (_) {}
    await _storage.deleteAll();
    final store = await SecureStore.getInstance();
    await store.clearAuthData(); // removes profile; keeps medications/triage
    emit(Unauthenticated());
  }

  Future<void> _onDeleteAccountRequested(
    DeleteAccountRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      await _repo.deleteAccount();
      await _storage.deleteAll();
      final store = await SecureStore.getInstance();
      await store.clearAll();
      emit(AccountDeleted());
      emit(Unauthenticated());
    } catch (e) {
      emit(AuthError(parseApiError(e)));
    }
  }

  // ── Utilities ─────────────────────────────────────────────────────────────

  static bool _isOffline(DioException e) =>
      e.type == DioExceptionType.connectionError ||
      e.type == DioExceptionType.connectionTimeout ||
      e.type == DioExceptionType.receiveTimeout ||
      e.type == DioExceptionType.sendTimeout;
}
