import 'dart:convert';
import 'cache_database.dart';

/// Read side of the cache-then-network strategy.
///
/// Returns parsed cached data for [path] for instant first paint, or null on
/// miss / parse failure. Ignores TTL: stale data is shown immediately and then
/// overwritten by the fresh network response within the same load cycle. The
/// write side is [OfflineCacheInterceptor], which persists every cached path's
/// response body keyed by request path.
class CacheReader {
  /// Optional factory override for tests; defaults to the sqflite singleton.
  static Future<AbstractCacheDatabase> Function() dbFactory =
      CacheDatabase.getInstance;

  static Future<T?> read<T>(
      String path, T Function(dynamic json) parse) async {
    try {
      final db = await dbFactory();
      final body = await db.getStale(path);
      if (body == null) return null;
      return parse(jsonDecode(body));
    } catch (_) {
      // Cache is best-effort: any read/parse failure falls through to network.
      return null;
    }
  }
}
