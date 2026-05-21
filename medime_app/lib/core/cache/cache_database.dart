import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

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

  @override
  Future<String?> get(String path) async {
    final rows = await _db.query(
      'api_cache',
      columns: ['body'],
      where: 'path = ?',
      whereArgs: [path],
    );
    return rows.isEmpty ? null : rows.first['body'] as String?;
  }

  static void resetForTest() => _instance = null;
}
