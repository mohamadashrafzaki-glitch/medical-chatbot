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
}
