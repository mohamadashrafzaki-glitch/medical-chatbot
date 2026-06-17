import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../cache/offline_cache_interceptor.dart';
import '../storage/token_storage.dart';
import '../utils/device_id.dart';

class ApiClient {
  static const String baseUrl = 'https://medime.dev/api';

  /// Test-only rate-limit bypass. Empty in release builds; set via
  /// `--dart-define=CI_BYPASS_SECRET=...` for integration_test runs so the
  /// emulator suite isn't throttled by the per-IP auth limiter. Matched
  /// against RATE_LIMIT_CI_SECRET server-side (backend skips limiters).
  static const String _ciBypassSecret =
      String.fromEnvironment('CI_BYPASS_SECRET');

  static Map<String, String> get _baseHeaders => {
        'Content-Type': 'application/json',
        if (_ciBypassSecret.isNotEmpty) 'x-ci-bypass-secret': _ciBypassSecret,
      };

  /// Called when a token refresh fails — wire this in service_locator.dart
  /// to dispatch CheckAuthStatus so the BLoC redirects to login.
  static void Function()? onSessionExpired;

  late final Dio _dio;
  late final Dio _refreshDio;
  // Shared instance — identical AndroidOptions/IOSOptions across every token
  // read/write site (BUG-APP-REFRESH-STORAGE-001).
  final FlutterSecureStorage _storage = tokenStorage;

  /// Singleton in-flight refresh. Concurrent 401s all await this ONE future
  /// instead of racing parallel POST /auth/refresh calls — the backend
  /// rotates the refresh token on first use, so a second parallel call would
  /// present a stale token, get 401 back, and wrongly wipe the session.
  Future<bool>? _refreshFuture;

  /// [dio] / [refreshDio] are injectable for tests only — production callers
  /// use the default constructor.
  ApiClient({Dio? dio, Dio? refreshDio}) {
    _dio = dio ??
        Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          headers: _baseHeaders,
        ));
    _refreshDio = refreshDio ??
        Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          headers: _baseHeaders,
        ));

    _dio.interceptors.add(OfflineCacheInterceptor());
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _storage.read(key: 'access_token');
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        return handler.next(options);
      },
      onError: (error, handler) async {
        // Refresh on ANY 401 as long as a refresh token exists in storage —
        // not only when the body carries code==TOKEN_EXPIRED. A null-token read
        // on release produces a 401 with body "Access token required"/"Invalid
        // token" and NO code; gating on the code left those 401s stuck without
        // a refresh attempt (BUG-APP-REFRESH-STORAGE-001).
        final hasRefreshToken =
            (await _storage.read(key: 'refresh_token')) != null;
        if (error.response?.statusCode == 401 && hasRefreshToken) {
          bool refreshed;
          try {
            refreshed = await refreshSession();
          } catch (_) {
            // Network failure (timeout/connection error/5xx) during refresh.
            // Tokens are preserved — propagate the original error so the
            // caller's offline path can keep the user signed in.
            return handler.next(error);
          }
          if (!refreshed) {
            // Refresh token rejected (or absent) — session already expired.
            return handler.next(error);
          }
          // Re-read the (rotated) access token and retry the original request.
          final newAccess = await _storage.read(key: 'access_token');
          if (newAccess == null) {
            return handler.next(error);
          }
          error.requestOptions.headers['Authorization'] = 'Bearer $newAccess';
          try {
            final retryResponse = await _dio.fetch(error.requestOptions);
            return handler.resolve(retryResponse);
          } on DioException catch (retryError) {
            return handler.next(retryError);
          }
        }
        return handler.next(error);
      },
    ));
  }

  /// Refreshes the session using the stored refresh token. Concurrent calls
  /// share a single in-flight attempt.
  ///
  /// Returns true on success (new tokens persisted), false when the backend
  /// rejected the refresh token (401/403 — tokens wiped, [onSessionExpired]
  /// fired) or no refresh token exists. Throws on network failures WITHOUT
  /// wiping tokens, so a phone-reboot launch before connectivity is up never
  /// signs the user out.
  Future<bool> refreshSession() {
    return _refreshFuture ??=
        _doRefresh().whenComplete(() => _refreshFuture = null);
  }

  Future<bool> _doRefresh() async {
    final refreshToken = await _storage.read(key: 'refresh_token');
    if (refreshToken == null) return false;
    // Stable device identity lets the backend replace this device's session
    // row instead of treating the refresh as a new device. A storage failure
    // here must NOT break refresh — fall back to sending without deviceId.
    String? deviceId;
    try {
      deviceId = await getDeviceId();
    } catch (_) {
      deviceId = null;
    }
    try {
      final response = await _refreshDio.post(
        '/auth/refresh',
        data: {
          'refreshToken': refreshToken,
          if (deviceId != null) 'deviceId': deviceId,
        },
      );
      final newAccess = response.data['accessToken'] as String?;
      final newRefresh = response.data['refreshToken'] as String?;
      if (newAccess == null || newRefresh == null) {
        // Backend answered 2xx but without tokens — treat as auth rejection.
        await _expireSession();
        return false;
      }
      // Persist BEFORE any retry so waiters re-read the rotated tokens.
      await _storage.write(key: 'access_token', value: newAccess);
      await _storage.write(key: 'refresh_token', value: newRefresh);
      return true;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) {
        // The refresh endpoint itself rejected the token — definitive expiry.
        await _expireSession();
        return false;
      }
      // connectionTimeout/sendTimeout/receiveTimeout/connectionError/5xx:
      // NOT an auth rejection — keep tokens and surface the failure.
      rethrow;
    }
  }

  Future<void> _expireSession() async {
    await _storage.deleteAll();
    onSessionExpired?.call();
  }

  Future<Response> get(String path, {Map<String, dynamic>? queryParams}) =>
      _dio.get(path, queryParameters: queryParams);

  Future<Response> post(String path, {dynamic data, Options? options}) =>
      _dio.post(path, data: data, options: options);

  /// Longer receive window for LLM-backed endpoints (DoctorBot chat/triage).
  /// LLM replies routinely exceed the default 15s; backend is bounded < 90s.
  static Options get llmOptions =>
      Options(receiveTimeout: const Duration(seconds: 120));

  Future<Response> put(String path, {dynamic data}) =>
      _dio.put(path, data: data);

  Future<Response> patch(String path, {dynamic data}) =>
      _dio.patch(path, data: data);

  Future<Response> delete(String path) => _dio.delete(path);
}
