import 'dart:convert';
import 'package:dio/dio.dart';
import 'cache_database.dart';

class OfflineCacheInterceptor extends Interceptor {
  final Future<AbstractCacheDatabase> Function() _dbFactory;

  static const _cachedPaths = {
    '/medical-history',
    '/appointments',
    '/medications',
    '/schedule',
    '/reports',
  };

  OfflineCacheInterceptor({Future<AbstractCacheDatabase> Function()? dbFactory})
      : _dbFactory = dbFactory ?? CacheDatabase.getInstance;

  bool _shouldCache(String path) => _cachedPaths.contains(path);

  @override
  Future<void> onResponse(
      Response response, ResponseInterceptorHandler handler) async {
    if (_shouldCache(response.requestOptions.path) && response.data != null) {
      try {
        final db = await _dbFactory();
        await db.put(response.requestOptions.path, jsonEncode(response.data));
      } catch (_) {}
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
      DioException err, ErrorInterceptorHandler handler) async {
    if (_isNetworkError(err) && _shouldCache(err.requestOptions.path)) {
      try {
        final db = await _dbFactory();
        final cached = await db.get(err.requestOptions.path);
        if (cached != null) {
          return handler.resolve(Response(
            requestOptions: err.requestOptions,
            data: jsonDecode(cached),
            statusCode: 200,
            extra: const {'fromCache': true},
          ));
        }
      } catch (_) {}
    }
    handler.next(err);
  }

  // response == null means no HTTP reply arrived (pure network failure).
  // Includes DioExceptionType.unknown which Dio 5.4 uses when the adapter
  // throws a non-Dio exception (e.g. SocketException on Android).
  bool _isNetworkError(DioException e) =>
      e.response == null &&
      (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.unknown);
}
