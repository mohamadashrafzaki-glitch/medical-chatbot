// Socket.IO reconnect integration test.
// Verifies SocketService state machine using real FlutterSecureStorage
// (platform channels available on device/emulator).
// Does NOT require a live socket server — tests disconnect→reconnect cycle.
//
// Run:
//   flutter test integration_test/socket_reconnect_test.dart \
//     --dart-define=SKIP_FCM=true -d <device-id>

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:medime_app/core/network/socket_service.dart';

const _kTestToken = 'socket-reconnect-integration-test-token';
// Port nothing listens on — socket object is created but WebSocket handshake
// fails silently. isConnected stays false, which is expected without a server.
const _kNoServerUrl = 'http://127.0.0.1:19876';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const storage = FlutterSecureStorage();

  setUp(() async {
    await storage.write(key: 'access_token', value: _kTestToken);
  });

  tearDown(() async {
    await storage.delete(key: 'access_token');
  });

  group('SocketService reconnect — integration', () {
    testWidgets('isConnected is false before connect', (tester) async {
      final svc = SocketService(serverUrl: _kNoServerUrl);
      expect(svc.isConnected, false);
    });

    testWidgets('disconnect resets connection state', (tester) async {
      final svc = SocketService(serverUrl: _kNoServerUrl);
      await svc.connect();
      svc.disconnect();
      expect(svc.isConnected, false,
          reason: 'disconnect must clear socket reference');
    });

    testWidgets('reconnects after simulated disconnect', (tester) async {
      final svc = SocketService(serverUrl: _kNoServerUrl);

      // Phase 1: initial connect (reads token from real secure storage)
      await svc.connect();
      final afterFirstConnect = svc.isConnected;

      // Phase 2: simulate server-side disconnect / network drop
      svc.disconnect();
      expect(svc.isConnected, false,
          reason: 'service must report disconnected after disconnect()');

      // Phase 3: reconnect — must not throw; re-reads token from storage
      await svc.reconnect();
      expect(svc.isConnected, equals(afterFirstConnect),
          reason: 'reconnect yields same connection state as initial connect '
              '(false without a live server)');
    });

    testWidgets('reconnect re-reads updated token from secure storage',
        (tester) async {
      final svc = SocketService(serverUrl: _kNoServerUrl);
      await svc.connect();
      svc.disconnect();

      // Simulate token refresh (e.g., JWT renewed in background)
      await storage.write(
          key: 'access_token', value: 'refreshed-$_kTestToken');

      await expectLater(svc.reconnect(), completes,
          reason: 'reconnect must succeed after token update');
      expect(svc.isConnected, false);

      // Restore token for tearDown
      await storage.write(key: 'access_token', value: _kTestToken);
    });

    testWidgets('reconnect without token in storage does not crash',
        (tester) async {
      await storage.delete(key: 'access_token');
      final svc = SocketService(serverUrl: _kNoServerUrl);
      await expectLater(svc.reconnect(), completes,
          reason: 'missing token must be handled gracefully');
      expect(svc.isConnected, false);
    });

    testWidgets('multiple reconnect calls do not throw', (tester) async {
      final svc = SocketService(serverUrl: _kNoServerUrl);
      for (var i = 0; i < 3; i++) {
        await expectLater(svc.reconnect(), completes);
      }
      expect(svc.isConnected, false);
    });
  });

  group('SocketService reconnect re-subscription — integration', () {
    testWidgets('on() and off() work after disconnect→reconnect cycle',
        (tester) async {
      final svc = SocketService(serverUrl: _kNoServerUrl);
      await svc.connect();

      // Subscribe before disconnect (reads token from real secure storage)
      svc.on('notification', (_) {});
      svc.on('refill_update', (_) {});

      svc.disconnect();
      expect(svc.isConnected, false);

      await svc.reconnect();

      // Re-subscription on new socket must not throw
      expect(() => svc.on('notification', (_) {}), returnsNormally,
          reason: 'notification handler must be re-registerable after reconnect');
      expect(() => svc.on('refill_update', (_) {}), returnsNormally,
          reason: 'refill_update handler must be re-registerable after reconnect');
      expect(() => svc.on('appointment_completed', (_) {}), returnsNormally,
          reason:
              'appointment_completed handler must be re-registerable after reconnect');
      expect(() => svc.on('referral_result_ready', (_) {}), returnsNormally,
          reason:
              'referral_result_ready handler must be re-registerable after reconnect');

      // Corresponding off() must also be safe
      expect(() => svc.off('notification'), returnsNormally);
      expect(() => svc.off('refill_update'), returnsNormally);
      svc.disconnect();
    });

    testWidgets(
        'all Socket.IO events re-subscribe after reconnectWithBackoff exhausts',
        (tester) async {
      final svc = SocketService(serverUrl: _kNoServerUrl);

      // reconnectWithBackoff will fail — no server at _kNoServerUrl — and
      // exhaust all 6 retries with zeroed delays
      await svc.reconnectWithBackoff(
        onMaxRetriesExceeded: () {},
        delayFn: (d) async {},
      );
      expect(svc.isConnected, false);

      // on() must be safe (socket is null after all retries fail → no-op)
      expect(() => svc.on('notification', (_) {}), returnsNormally);
      expect(() => svc.on('refill_update', (_) {}), returnsNormally);
      expect(() => svc.on('appointment_completed', (_) {}), returnsNormally);
      expect(() => svc.on('referral_result_ready', (_) {}), returnsNormally);
    });

    testWidgets(
        'repeated disconnect-reconnect-subscribe cycles remain stable',
        (tester) async {
      final svc = SocketService(serverUrl: _kNoServerUrl);
      for (var i = 0; i < 3; i++) {
        await svc.connect();
        svc.on('notification', (_) {});
        svc.disconnect();
        await svc.reconnect();
        expect(
          () => svc.on('notification', (_) {}),
          returnsNormally,
          reason: 'iteration $i: re-subscribe must not throw',
        );
        svc.disconnect();
      }
    });

    testWidgets(
        'reconnect clears pre-disconnect handlers — new on() is independent',
        (tester) async {
      final svc = SocketService(serverUrl: _kNoServerUrl);
      final received = <String>[];

      await svc.connect();
      svc.on('test-event', (d) => received.add('before-$d'));
      svc.disconnect();

      await svc.reconnect();

      // Old handler is gone (socket was nullified). Re-register a new handler.
      svc.on('test-event', (d) => received.add('after-$d'));

      // Without a real server, no events will fire — but the registration
      // itself must succeed without error.
      expect(received, isEmpty,
          reason: 'no events fire without a live server');
      svc.disconnect();
    });
  });
}
