// Offline cache integration test
//
// Tests OfflineCacheInterceptor with a real on-device SQLite database.
// Unlike the unit tests in test/cache/ (which use an in-memory map), this
// suite exercises the full stack: Dio adapter → interceptor → SQLite → response.
//
// Run on Android emulator:
//   flutter test integration_test/offline_cache_test.dart \
//     -d emulator-5554 --dart-define=SKIP_FCM=true

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:medime_app/core/cache/cache_database.dart';
import 'package:medime_app/core/cache/offline_cache_interceptor.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens a fresh, isolated SQLite database for each test so runs never
/// contaminate each other. Uses a different file name from the production DB.
Future<AbstractCacheDatabase> _freshDb(String label) async {
  final dir = await getDatabasesPath();
  final path = p.join(dir, 'offline_integ_$label.db');
  await deleteDatabase(path);
  final raw = await openDatabase(
    path,
    version: 1,
    onCreate: (db, _) => db.execute(
      'CREATE TABLE api_cache ('
      '  path TEXT PRIMARY KEY,'
      '  body TEXT NOT NULL,'
      '  cached_at INTEGER NOT NULL'
      ')',
    ),
  );
  return _TestDb(raw);
}

class _TestDb implements AbstractCacheDatabase {
  final Database _db;
  _TestDb(this._db);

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
    final rows = await _db.query('api_cache',
        columns: ['body'], where: 'path = ?', whereArgs: [path]);
    return rows.isEmpty ? null : rows.first['body'] as String?;
  }
}

/// Adapter that returns a fixed JSON payload — simulates network online.
class _OnlineAdapter implements HttpClientAdapter {
  final dynamic data;
  _OnlineAdapter(this.data);

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<dynamic>? cancelFuture) async {
    return ResponseBody.fromString(
      jsonEncode(data),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Adapter that throws a connection error — simulates network offline.
class _OfflineAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<dynamic>? cancelFuture) async {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionError,
      message: 'Simulated: no network',
    );
  }

  @override
  void close({bool force = false}) {}
}

Dio _makeDio(HttpClientAdapter adapter, AbstractCacheDatabase db) {
  final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api'));
  dio.httpClientAdapter = adapter;
  dio.interceptors.add(OfflineCacheInterceptor(dbFactory: () async => db));
  return dio;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('OfflineCacheInterceptor — real SQLite integration', () {
    test(
        'online response for /medical-history is persisted in SQLite '
        'and served back when network is disabled', () async {
      final db = await _freshDb('mh');

      final payload = [
        {'event_type': 'appointment', 'event_date': '2026-05-01', 'id': 'integ-1'},
        {'event_type': 'lab_result', 'event_date': '2026-05-10', 'id': 'integ-2'},
      ];

      // Online: successful request should write to SQLite.
      final onlineResp =
          await _makeDio(_OnlineAdapter(payload), db).get('/medical-history');
      expect(onlineResp.statusCode, 200,
          reason: 'Online response must return 200');
      expect(onlineResp.extra['fromCache'], isNot(true),
          reason: 'Online response must NOT be flagged as from-cache');

      // Verify row landed in the real SQLite file.
      final raw = await db.get('/medical-history');
      expect(raw, isNotNull, reason: 'SQLite must contain a cached row');
      expect(jsonDecode(raw!), equals(payload),
          reason: 'Cached payload must match the server response');

      // Offline: same DB, connection-error adapter — interceptor must serve cache.
      final offlineResp =
          await _makeDio(_OfflineAdapter(), db).get('/medical-history');
      expect(offlineResp.statusCode, 200,
          reason: 'Offline response must return 200 from cache');
      expect(offlineResp.data, equals(payload),
          reason: 'Offline data must match the originally cached payload');
      expect(offlineResp.extra['fromCache'], isTrue,
          reason: 'Offline response must be flagged fromCache=true');
    });

    test(
        'online response for /appointments is persisted in SQLite '
        'and served back when network is disabled', () async {
      final db = await _freshDb('appts');

      final payload = [
        {'id': 'appt-integ-1', 'status': 'confirmed', 'doctor': 'Dr. Adam Smith'},
      ];

      await _makeDio(_OnlineAdapter(payload), db).get('/appointments');

      final offlineResp =
          await _makeDio(_OfflineAdapter(), db).get('/appointments');
      expect(offlineResp.statusCode, 200);
      expect(offlineResp.data, equals(payload));
      expect(offlineResp.extra['fromCache'], isTrue);
    });

    test(
        'throws DioException when network is disabled '
        'and no cached data exists for the route', () async {
      final db = await _freshDb('nocache');

      await expectLater(
        () => _makeDio(_OfflineAdapter(), db).get('/medical-history'),
        throwsA(isA<DioException>()),
        reason: 'No cache + offline must propagate the original DioException',
      );
    });

    test(
        'fresh online response overwrites stale SQLite row '
        'and stale data is no longer served offline', () async {
      final db = await _freshDb('stale');

      // Seed stale data directly.
      await db.put(
        '/medical-history',
        jsonEncode([
          {'event_type': 'stale', 'event_date': '2025-01-01'}
        ]),
      );

      // New server response should overwrite.
      final fresh = [
        {'event_type': 'fresh', 'event_date': '2026-06-01', 'id': 'fresh-1'}
      ];
      await _makeDio(_OnlineAdapter(fresh), db).get('/medical-history');

      // Offline now serves the fresh row, not the stale one.
      final resp =
          await _makeDio(_OfflineAdapter(), db).get('/medical-history');
      expect(resp.data, equals(fresh),
          reason: 'Stale row must be replaced by the fresh server response');
      expect(resp.extra['fromCache'], isTrue);
    });

    test(
        'uncached path /notifications is NOT saved to SQLite '
        'and DioException propagates when offline', () async {
      final db = await _freshDb('uncached');

      // Online request for a non-cached path: should succeed but not store.
      final onlinePayload = [
        {'id': 'notif-1', 'message': 'Test'}
      ];
      await _makeDio(_OnlineAdapter(onlinePayload), db).get('/notifications');
      expect(await db.get('/notifications'), isNull,
          reason: '/notifications is not in _cachedPaths so must not be stored');

      // Offline with no cache: must throw.
      await expectLater(
        () => _makeDio(_OfflineAdapter(), db).get('/notifications'),
        throwsA(isA<DioException>()),
        reason: 'Uncached path offline must throw, not silently return null',
      );
    });
  });
}
