import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/core/cache/cache_database.dart';
import 'package:medime_app/core/cache/cache_reader.dart';

class _MemoryCache implements AbstractCacheDatabase {
  final Map<String, String> store;
  _MemoryCache(this.store);

  @override
  Future<void> put(String path, String body) async => store[path] = body;

  @override
  Future<String?> get(String path) async => store[path];

  @override
  Future<String?> getStale(String path) async => store[path];
}

void main() {
  tearDown(() {
    // Restore default factory after overriding it per-test.
    CacheReader.dbFactory = CacheDatabase.getInstance;
  });

  group('CacheReader.read', () {
    test('returns parsed list on cache hit', () async {
      final db = _MemoryCache({
        '/medications': jsonEncode([
          {'id': 'm1'},
          {'id': 'm2'},
        ]),
      });
      CacheReader.dbFactory = () async => db;

      final result = await CacheReader.read<List<String>>(
        '/medications',
        (j) => (j as List).map((e) => e['id'] as String).toList(),
      );

      expect(result, ['m1', 'm2']);
    });

    test('returns null on cache miss', () async {
      CacheReader.dbFactory = () async => _MemoryCache({});

      final result = await CacheReader.read<List<String>>(
        '/medications',
        (j) => (j as List).cast<String>(),
      );

      expect(result, isNull);
    });

    test('returns null (no throw) when parse fails on malformed cache', () async {
      final db = _MemoryCache({'/medications': 'not-json'});
      CacheReader.dbFactory = () async => db;

      final result = await CacheReader.read<List<String>>(
        '/medications',
        (j) => (j as List).cast<String>(),
      );

      expect(result, isNull);
    });
  });
}
