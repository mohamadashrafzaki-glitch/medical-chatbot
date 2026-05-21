import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/core/cache/cache_database.dart';
import 'package:medime_app/core/cache/offline_cache_interceptor.dart';

class _MemoryCache implements AbstractCacheDatabase {
  final _store = <String, String>{};

  @override
  Future<void> put(String path, String body) async => _store[path] = body;

  @override
  Future<String?> get(String path) async => _store[path];
}

class _MockAdapter implements HttpClientAdapter {
  bool shouldFail = false;
  dynamic responseData;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<dynamic>? cancelFuture) async {
    if (shouldFail) throw Exception('No network');
    return ResponseBody.fromString(
      jsonEncode(responseData ?? []),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _ErrorAdapter implements HttpClientAdapter {
  final int statusCode;
  _ErrorAdapter({required this.statusCode});

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<dynamic>? cancelFuture) async {
    return ResponseBody.fromString(
      '{"error":"not found"}',
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _MemoryCache db;
  late Dio dio;
  late _MockAdapter adapter;

  setUp(() {
    db = _MemoryCache();
    adapter = _MockAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://test.local/api'));
    dio.httpClientAdapter = adapter;
    dio.interceptors.add(OfflineCacheInterceptor(dbFactory: () async => db));
  });

  group('OfflineCacheInterceptor — caching', () {
    test('caches /medical-history on success', () async {
      final data = [
        {'event_type': 'appointment', 'event_date': '2026-01-01'}
      ];
      adapter.responseData = data;

      final r = await dio.get('/medical-history');

      expect(r.statusCode, 200);
      expect(db._store['/medical-history'], isNotNull);
      expect(jsonDecode(db._store['/medical-history']!), equals(data));
    });

    test('caches /appointments on success', () async {
      final data = [
        {'id': 'appt-1', 'status': 'confirmed'}
      ];
      adapter.responseData = data;

      await dio.get('/appointments');

      expect(db._store['/appointments'], isNotNull);
      expect(jsonDecode(db._store['/appointments']!), equals(data));
    });

    test('does NOT cache unconfigured path /doctors', () async {
      adapter.responseData = [
        {'id': 'doc-1'}
      ];

      await dio.get('/doctors');

      expect(db._store['/doctors'], isNull);
    });

    test('overwrites stale cache with fresh response', () async {
      await db.put('/medical-history', jsonEncode([
        {'event_type': 'old'}
      ]));

      final fresh = [
        {'event_type': 'new', 'event_date': '2026-05-21'}
      ];
      adapter.responseData = fresh;

      await dio.get('/medical-history');

      expect(jsonDecode(db._store['/medical-history']!), equals(fresh));
    });
  });

  group('OfflineCacheInterceptor — offline fallback', () {
    test('serves cached /medical-history when network fails', () async {
      final cached = [
        {'event_type': 'lab_result', 'event_date': '2026-01-15'}
      ];
      await db.put('/medical-history', jsonEncode(cached));
      adapter.shouldFail = true;

      final r = await dio.get('/medical-history');

      expect(r.statusCode, 200);
      expect(r.data, equals(cached));
      expect(r.extra['fromCache'], isTrue);
    });

    test('serves cached /appointments when network fails', () async {
      final cached = [
        {'id': 'appt-2', 'status': 'pending'}
      ];
      await db.put('/appointments', jsonEncode(cached));
      adapter.shouldFail = true;

      final r = await dio.get('/appointments');

      expect(r.statusCode, 200);
      expect(r.data, equals(cached));
      expect(r.extra['fromCache'], isTrue);
    });

    test('throws DioException when network fails and no cache exists', () async {
      adapter.shouldFail = true;

      await expectLater(
        () => dio.get('/medical-history'),
        throwsA(isA<DioException>()),
      );
    });

    test('does NOT serve cache for HTTP error responses (e.g. 404)', () async {
      await db.put('/medical-history', jsonEncode([
        {'event_type': 'old'}
      ]));
      dio.httpClientAdapter = _ErrorAdapter(statusCode: 404);

      await expectLater(
        () => dio.get('/medical-history'),
        throwsA(isA<DioException>().having(
          (e) => e.response?.statusCode,
          'statusCode',
          404,
        )),
      );
    });
  });
}
