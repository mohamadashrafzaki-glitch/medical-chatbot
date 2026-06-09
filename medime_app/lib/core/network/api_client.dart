import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../cache/offline_cache_interceptor.dart';

class ApiClient {
  static const String baseUrl = 'https://medime.dev/api';

  /// Called when a token refresh fails — wire this in service_locator.dart
  /// to dispatch CheckAuthStatus so the BLoC redirects to login.
  static void Function()? onSessionExpired;

  late final Dio _dio;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  ApiClient() {
    _dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'Content-Type': 'application/json'},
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
        if (error.response?.statusCode == 401 &&
            error.response?.data?['code'] == 'TOKEN_EXPIRED') {
          // Try refresh
          try {
            final refreshToken = await _storage.read(key: 'refresh_token');
            if (refreshToken != null) {
              final response = await Dio().post(
                '$baseUrl/auth/refresh',
                data: {'refreshToken': refreshToken},
              );
              final newAccess = response.data['accessToken'] as String?;
              final newRefresh = response.data['refreshToken'] as String?;
              if (newAccess == null || newRefresh == null) {
                await _storage.deleteAll();
                onSessionExpired?.call();
                return handler.next(error);
              }
              await _storage.write(key: 'access_token', value: newAccess);
              await _storage.write(key: 'refresh_token', value: newRefresh);

              // Retry original request
              error.requestOptions.headers['Authorization'] = 'Bearer $newAccess';
              final retryResponse = await _dio.fetch(error.requestOptions);
              return handler.resolve(retryResponse);
            }
          } catch (_) {
            await _storage.deleteAll();
            onSessionExpired?.call();
          }
        }
        return handler.next(error);
      },
    ));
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
