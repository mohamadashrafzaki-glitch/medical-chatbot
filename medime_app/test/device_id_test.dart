import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/core/utils/device_id.dart';

// ---------------------------------------------------------------------------
// Secure-storage channel mock (same pattern as api_client_refresh_test.dart)
// ---------------------------------------------------------------------------
const _kChannel =
    MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
Map<String, String> _store = {};
int _readCalls = 0;

void _setupStorage([Map<String, String>? init]) {
  _store = Map<String, String>.from(init ?? {});
  _readCalls = 0;
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_kChannel, (call) async {
    final args = call.arguments is Map
        ? Map<Object?, Object?>.from(call.arguments as Map)
        : <Object?, Object?>{};
    switch (call.method) {
      case 'read':
        _readCalls++;
        return _store[args['key'] as String?];
      case 'write':
        _store[args['key'] as String] = args['value'] as String? ?? '';
        return null;
      case 'delete':
        _store.remove(args['key'] as String?);
        return null;
      case 'deleteAll':
        _store.clear();
        return null;
      case 'readAll':
        return Map<String, String>.from(_store);
      default:
        return null;
    }
  });
}

/// RFC 4122 UUID v4: 8-4-4-4-12 lowercase hex, version nibble 4,
/// variant nibble 8/9/a/b.
final _uuidV4 = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    DeviceIdProvider.resetCache();
    _setupStorage();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_kChannel, null);
  });

  group('getDeviceId()', () {
    test('generates a valid UUID v4 and persists it under device_id',
        () async {
      final id = await getDeviceId();

      expect(id, matches(_uuidV4));
      expect(_store['device_id'], id);
    });

    test('returns the already-stored device_id without regenerating',
        () async {
      const existing = '123e4567-e89b-42d3-a456-426614174000';
      _setupStorage({'device_id': existing});

      expect(await getDeviceId(), existing);
      expect(_store['device_id'], existing);
    });

    test('caches in-process: storage read happens once across calls',
        () async {
      final first = await getDeviceId();
      final readsAfterFirst = _readCalls;
      final second = await getDeviceId();

      expect(second, first);
      expect(_readCalls, readsAfterFirst,
          reason: 'second call must be served from the static cache');
    });

    test('concurrent first calls resolve to one single identity', () async {
      final ids = await Future.wait(
          [getDeviceId(), getDeviceId(), getDeviceId()]);

      expect(ids.toSet(), hasLength(1));
      expect(_store['device_id'], ids.first);
    });

    test('storage failure is not cached — next call retries and succeeds',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_kChannel, (call) async {
        throw PlatformException(code: 'storage_unavailable');
      });

      await expectLater(getDeviceId(), throwsA(isA<PlatformException>()));

      _setupStorage();
      final id = await getDeviceId();
      expect(id, matches(_uuidV4));
      expect(_store['device_id'], id);
    });
  });
}
