import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

// Expiry policy:
// - Entries older than [kCacheTtlMs] are treated as cache misses during
//   offline fallback — stale medical data must not be silently presented.
// - When the server is reachable, [put] always overwrites the entry and
//   resets the TTL clock, so stale data is never served while online.
// - Expired entries are NOT eagerly deleted; they are overwritten silently
//   by the next successful server response.
const int kCacheTtlMs = 24 * 60 * 60 * 1000; // 24 hours

abstract class AbstractCacheDatabase {
  Future<void> put(String path, String body);
  Future<String?> get(String path);
}

class CacheDatabase implements AbstractCacheDatabase {
  static CacheDatabase? _instance;
  late final Database _db;

  CacheDatabase._(this._db);

  static Future<CacheDatabase> getInstance() async {
    if (_instance != null) return _instance!;
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      p.join(dir, 'api_cache.db'),
      version: 1,
      onCreate: (db, _) => db.execute(
        'CREATE TABLE api_cache ('
        '  path TEXT PRIMARY KEY,'
        '  body TEXT NOT NULL,'
        '  cached_at INTEGER NOT NULL'
        ')',
      ),
    );
    _instance = CacheDatabase._(db);
    return _instance!;
  }

  @override
  Future<void> put(String path, String body) => _db.insert(
        'api_cache',
        {
          'path': path,
          'body': body,
          'cached_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  // Returns null when no entry exists OR when the entry is older than
  // [kCacheTtlMs]. Expired rows remain in the DB until overwritten by the
  // next successful server response — no eager cleanup is needed.
  @override
  Future<String?> get(String path) async {
    final cutoff = DateTime.now().millisecondsSinceEpoch - kCacheTtlMs;
    final rows = await _db.query(
      'api_cache',
      columns: ['body'],
      where: 'path = ? AND cached_at > ?',
      whereArgs: [path, cutoff],
    );
    return rows.isEmpty ? null : rows.first['body'] as String?;
  }

  static void resetForTest() => _instance = null;
}
