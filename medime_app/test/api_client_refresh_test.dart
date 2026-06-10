import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/core/network/api_client.dart';
import 'package:medime_app/core/utils/device_id.dart';

// ---------------------------------------------------------------------------
// Secure-storage channel mock (same pattern as auth_bloc_test.dart)
// ---------------------------------------------------------------------------
const _kChannel =
    MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
Map<String, String> _store = {};

void _setupStorage([Map<String, String>? init]) {
  _store = Map<String, String>.from(init ?? {});
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_kChannel, (call) async {
    final args = call.arguments is Map
        ? Map<Object?, Object?>.from(call.arguments as Map)
        : <Object?, Object?>{};
    switch (call.method) {
      case 'read':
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

// ---------------------------------------------------------------------------
// Fake HTTP adapter — routes every request through a handler closure
// ---------------------------------------------------------------------------
class _FakeAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;
  _FakeAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(RequestOptions options,
          Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Map<String, dynamic> data, int status) =>
    ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

// ---------------------------------------------------------------------------
// Helpers to build an ApiClient wired to fake adapters
// ---------------------------------------------------------------------------
Dio _testDio(Future<ResponseBody> Function(RequestOptions) handler) {
  final dio = Dio(BaseOptions(
    baseUrl: ApiClient.baseUrl,
    headers: {'Content-Type': 'application/json'},
  ));
  dio.httpClientAdapter = _FakeAdapter(handler);
  return dio;
}

// ===========================================================================
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late int sessionExpiredCalls;

  setUp(() {
    sessionExpiredCalls = 0;
    ApiClient.onSessionExpired = () => sessionExpiredCalls++;
    DeviceIdProvider.resetCache();
    _setupStorage({'access_token': 'old-access', 'refresh_token': 'rt-1'});
  });

  tearDown(() {
    ApiClient.onSessionExpired = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_kChannel, null);
  });

  // =========================================================================
  group('401 interceptor — shared refresh singleton', () {
    test('concurrent 401s trigger exactly one refresh call', () async {
      var refreshCalls = 0;

      final mainDio = _testDio((options) async {
        final auth = options.headers['Authorization'] as String?;
        if (auth == 'Bearer old-access') {
          return _jsonBody({'code': 'TOKEN_EXPIRED'}, 401);
        }
        expect(auth, 'Bearer new-access');
        return _jsonBody({'ok': true}, 200);
      });

      final refreshDio = _testDio((options) async {
        refreshCalls++;
        // Hold the refresh in flight long enough for every concurrent 401
        // handler to attach to the shared future.
        await Future<void>.delayed(const Duration(milliseconds: 100));
        return _jsonBody(
            {'accessToken': 'new-access', 'refreshToken': 'rt-2'}, 200);
      });

      final client = ApiClient(dio: mainDio, refreshDio: refreshDio);

      final responses = await Future.wait([
        client.get('/data/a'),
        client.get('/data/b'),
        client.get('/data/c'),
      ]);

      expect(refreshCalls, 1);
      for (final r in responses) {
        expect(r.statusCode, 200);
        expect(r.data['ok'], true);
      }
      expect(_store['access_token'], 'new-access');
      expect(_store['refresh_token'], 'rt-2');
      expect(sessionExpiredCalls, 0);
    });
  });

  // =========================================================================
  group('401 interceptor — refresh network failure', () {
    test('connection error during refresh does NOT clear secure storage',
        () async {
      final mainDio = _testDio(
          (options) async => _jsonBody({'code': 'TOKEN_EXPIRED'}, 401));

      final refreshDio = _testDio((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });

      final client = ApiClient(dio: mainDio, refreshDio: refreshDio);

      await expectLater(client.get('/data'), throwsA(isA<DioException>()));

      // Tokens preserved — phone-reboot-before-network must not sign out.
      expect(_store['access_token'], 'old-access');
      expect(_store['refresh_token'], 'rt-1');
      expect(sessionExpiredCalls, 0);
    });

    test('refreshSession() rethrows network error without wiping tokens',
        () async {
      final mainDio = _testDio((options) async => _jsonBody({}, 200));
      final refreshDio = _testDio((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
        );
      });

      final client = ApiClient(dio: mainDio, refreshDio: refreshDio);

      await expectLater(client.refreshSession(), throwsA(isA<DioException>()));
      expect(_store['access_token'], 'old-access');
      expect(_store['refresh_token'], 'rt-1');
      expect(sessionExpiredCalls, 0);
    });

    test('refresh 5xx does NOT clear secure storage', () async {
      final mainDio = _testDio(
          (options) async => _jsonBody({'code': 'TOKEN_EXPIRED'}, 401));
      final refreshDio =
          _testDio((options) async => _jsonBody({'error': 'down'}, 503));

      final client = ApiClient(dio: mainDio, refreshDio: refreshDio);

      await expectLater(client.get('/data'), throwsA(isA<DioException>()));
      expect(_store['access_token'], 'old-access');
      expect(_store['refresh_token'], 'rt-1');
      expect(sessionExpiredCalls, 0);
    });
  });

  // =========================================================================
  group('401 interceptor — refresh auth rejection', () {
    test('refresh 401 clears storage and fires onSessionExpired once',
        () async {
      final mainDio = _testDio(
          (options) async => _jsonBody({'code': 'TOKEN_EXPIRED'}, 401));
      final refreshDio = _testDio(
          (options) async => _jsonBody({'error': 'invalid token'}, 401));

      final client = ApiClient(dio: mainDio, refreshDio: refreshDio);

      await expectLater(client.get('/data'), throwsA(isA<DioException>()));

      expect(_store, isEmpty);
      expect(sessionExpiredCalls, 1);
    });

    test('refresh 403 clears storage and fires onSessionExpired', () async {
      final mainDio = _testDio(
          (options) async => _jsonBody({'code': 'TOKEN_EXPIRED'}, 401));
      final refreshDio =
          _testDio((options) async => _jsonBody({'error': 'forbidden'}, 403));

      final client = ApiClient(dio: mainDio, refreshDio: refreshDio);

      await expectLater(client.get('/data'), throwsA(isA<DioException>()));

      expect(_store, isEmpty);
      expect(sessionExpiredCalls, 1);
    });
  });

  // =========================================================================
  group('refreshSession() — proactive use (AuthBloc startup path)', () {
    test('success returns true and rotates stored tokens', () async {
      final mainDio = _testDio((options) async => _jsonBody({}, 200));
      final refreshDio = _testDio((options) async => _jsonBody(
          {'accessToken': 'new-access', 'refreshToken': 'rt-2'}, 200));

      final client = ApiClient(dio: mainDio, refreshDio: refreshDio);

      expect(await client.refreshSession(), isTrue);
      expect(_store['access_token'], 'new-access');
      expect(_store['refresh_token'], 'rt-2');
      expect(sessionExpiredCalls, 0);
    });

    test(
        'refresh body includes a non-empty deviceId that stays stable '
        'across two calls (BUG-APP-019/B3)', () async {
      final refreshBodies = <Map<String, dynamic>>[];

      final mainDio = _testDio((options) async => _jsonBody({}, 200));
      var rotation = 1;
      final refreshDio = _testDio((options) async {
        refreshBodies.add(Map<String, dynamic>.from(options.data as Map));
        rotation++;
        return _jsonBody(
            {'accessToken': 'access-$rotation', 'refreshToken': 'rt-$rotation'},
            200);
      });

      final client = ApiClient(dio: mainDio, refreshDio: refreshDio);

      // Two sequential refreshes (the in-flight singleton resets after each).
      expect(await client.refreshSession(), isTrue);
      expect(await client.refreshSession(), isTrue);

      expect(refreshBodies, hasLength(2));
      final firstDeviceId = refreshBodies[0]['deviceId'] as String?;
      expect(firstDeviceId, isNotNull);
      expect(firstDeviceId, isNotEmpty);
      // Same device identity on every refresh — and persisted for next launch.
      expect(refreshBodies[1]['deviceId'], firstDeviceId);
      expect(_store['device_id'], firstDeviceId);
      // Refresh-token rotation semantics untouched.
      expect(refreshBodies[0]['refreshToken'], 'rt-1');
      expect(refreshBodies[1]['refreshToken'], 'rt-2');
      expect(sessionExpiredCalls, 0);
    });

    test('missing refresh token returns false without wiping or notifying',
        () async {
      _setupStorage({'access_token': 'old-access'});
      final mainDio = _testDio((options) async => _jsonBody({}, 200));
      final refreshDio = _testDio((options) async {
        fail('refresh endpoint must not be called without a refresh token');
      });

      final client = ApiClient(dio: mainDio, refreshDio: refreshDio);

      expect(await client.refreshSession(), isFalse);
      expect(_store['access_token'], 'old-access');
      expect(sessionExpiredCalls, 0);
    });
  });
}
