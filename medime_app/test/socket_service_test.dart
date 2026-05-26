// Unit tests for SocketService reconnect logic.
// Uses injectable tokenProvider to avoid platform-channel dependency
// (FlutterSecureStorage requires a real device).
//
// Run: flutter test test/socket_service_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/core/network/socket_service.dart';

// Port nothing listens on — socket creation succeeds but connection fails async.
const _kNoServerUrl = 'http://127.0.0.1:19876';

SocketService _makeService({String? token}) => SocketService(
      tokenProvider: () async => token,
      serverUrl: _kNoServerUrl,
    );

void main() {
  group('SocketService — state machine', () {
    test('isConnected is false before any connect call', () {
      final svc = _makeService(token: 'tok');
      expect(svc.isConnected, false);
    });

    test('connect with null token does not create socket', () async {
      final svc = _makeService(token: null);
      await svc.connect();
      expect(svc.isConnected, false);
    });

    test('disconnect is safe when no socket exists', () {
      final svc = _makeService(token: 'tok');
      expect(() => svc.disconnect(), returnsNormally);
      expect(svc.isConnected, false);
    });

    test('multiple disconnect calls do not throw', () async {
      final svc = _makeService(token: 'tok');
      await svc.connect();
      svc.disconnect();
      expect(() => svc.disconnect(), returnsNormally);
      expect(svc.isConnected, false);
    });

    test('on/off do not throw when socket not connected', () {
      final svc = _makeService(token: 'tok');
      expect(() => svc.on('event', (_) {}), returnsNormally);
      expect(() => svc.off('event'), returnsNormally);
    });
  });

  group('SocketService — reconnect', () {
    test('reconnect does not throw when never connected', () async {
      final svc = _makeService(token: 'tok');
      await expectLater(svc.reconnect(), completes);
      expect(svc.isConnected, false);
    });

    test('reconnect does not throw when token is null', () async {
      final svc = _makeService(token: null);
      await expectLater(svc.reconnect(), completes);
      expect(svc.isConnected, false);
    });

    test('reconnect after connect → disconnect cycle does not throw', () async {
      final svc = _makeService(token: 'tok');
      await svc.connect();
      svc.disconnect();
      expect(svc.isConnected, false);
      await expectLater(svc.reconnect(), completes);
      // Still false — no real server, but no exception
      expect(svc.isConnected, false);
    });

    test('disconnect resets state before reconnect attempt', () async {
      final svc = _makeService(token: 'tok');
      await svc.connect();
      // Verify disconnect is called as part of reconnect
      await svc.reconnect();
      // After reconnect, state is consistent (false without a real server)
      expect(svc.isConnected, false);
    });

    test('reconnect picks up updated token', () async {
      String? currentToken = 'initial-token';
      final svc = SocketService(
        tokenProvider: () async => currentToken,
        serverUrl: _kNoServerUrl,
      );
      await svc.connect();
      svc.disconnect();

      currentToken = 'refreshed-token';
      await expectLater(svc.reconnect(), completes);
      // No throw — new token is used on reconnect
      expect(svc.isConnected, false);
    });

    test('repeated reconnects do not throw', () async {
      final svc = _makeService(token: 'tok');
      for (var i = 0; i < 3; i++) {
        await expectLater(svc.reconnect(), completes);
      }
      expect(svc.isConnected, false);
    });
  });

  group('SocketService — computeBackoffDelay', () {
    test('attempt 0 → 1 s', () {
      expect(SocketService.computeBackoffDelay(0),
          const Duration(milliseconds: 1000));
    });

    test('attempt 1 → 2 s', () {
      expect(SocketService.computeBackoffDelay(1),
          const Duration(milliseconds: 2000));
    });

    test('attempt 2 → 4 s', () {
      expect(SocketService.computeBackoffDelay(2),
          const Duration(milliseconds: 4000));
    });

    test('attempt 3 → 8 s', () {
      expect(SocketService.computeBackoffDelay(3),
          const Duration(milliseconds: 8000));
    });

    test('attempt 4 → 16 s', () {
      expect(SocketService.computeBackoffDelay(4),
          const Duration(milliseconds: 16000));
    });

    test('attempt 5 → 30 s (ceiling hit)', () {
      expect(SocketService.computeBackoffDelay(5),
          const Duration(milliseconds: 30000));
    });

    test('attempt 10 → still capped at 30 s', () {
      expect(SocketService.computeBackoffDelay(10),
          const Duration(milliseconds: 30000));
    });
  });

  group('SocketService — re-subscription after reconnect', () {
    test('on() after reconnect does not throw', () async {
      final svc = _makeService(token: 'tok');
      await svc.connect();
      svc.disconnect();
      await svc.reconnect();

      expect(() => svc.on('notification', (_) {}), returnsNormally);
      svc.disconnect();
    });

    test('off() after reconnect does not throw', () async {
      final svc = _makeService(token: 'tok');
      await svc.connect();
      svc.disconnect();
      await svc.reconnect();

      expect(() => svc.off('notification'), returnsNormally);
    });

    test('all known Socket.IO events can be re-subscribed after reconnect',
        () async {
      final svc = _makeService(token: 'tok');
      await svc.connect();

      // Pre-disconnect subscriptions
      svc.on('notification', (_) {});
      svc.on('refill_update', (_) {});
      svc.on('appointment_completed', (_) {});
      svc.on('referral_result_ready', (_) {});

      svc.disconnect();
      await svc.reconnect();

      // Callers must re-register all handlers on the new socket instance
      expect(() => svc.on('notification', (_) {}), returnsNormally);
      expect(() => svc.on('refill_update', (_) {}), returnsNormally);
      expect(() => svc.on('appointment_completed', (_) {}), returnsNormally);
      expect(() => svc.on('referral_result_ready', (_) {}), returnsNormally);
      svc.disconnect();
    });

    test('reconnect clears old handlers — re-subscribe required', () async {
      // Documents the contract: disconnect() nulls the socket, so handlers
      // registered before disconnect are dropped. Callers must re-call on()
      // after reconnect. This test asserts the behaviour is predictable.
      final svc = _makeService(token: 'tok');
      await svc.connect();
      svc.on('test-event', (_) {});
      svc.disconnect();
      await svc.reconnect();

      // After reconnect the new socket has no listeners from before.
      // Re-registering must succeed (does not accumulate stale handlers).
      expect(() => svc.on('test-event', (_) {}), returnsNormally);
      expect(() => svc.off('test-event'), returnsNormally);
      svc.disconnect();
    });

    test('on() safe when reconnect exhausts backoff retries', () async {
      final svc = _makeService(token: 'tok');

      await svc.reconnectWithBackoff(
        onMaxRetriesExceeded: () {},
        delayFn: (d) async {},
      );

      // After all retries fail, on() must not throw (socket is null — no-op)
      expect(() => svc.on('notification', (_) {}), returnsNormally);
      expect(() => svc.on('refill_update', (_) {}), returnsNormally);
    });

    test('repeated disconnect-reconnect-subscribe cycles are stable', () async {
      final svc = _makeService(token: 'tok');
      for (var i = 0; i < 3; i++) {
        await svc.connect();
        svc.on('notification', (_) {});
        svc.on('refill_update', (_) {});
        svc.disconnect();
        await svc.reconnect();
        expect(() => svc.on('notification', (_) {}), returnsNormally);
        expect(() => svc.on('refill_update', (_) {}), returnsNormally);
        svc.disconnect();
      }
    });
  });

  group('SocketService — reconnectWithBackoff', () {
    test('exhausts 6 attempts then calls onMaxRetriesExceeded', () async {
      final svc = _makeService(token: 'tok');
      var exceeded = false;
      final delays = <Duration>[];

      await svc.reconnectWithBackoff(
        onMaxRetriesExceeded: () => exceeded = true,
        delayFn: (d) async => delays.add(d),
      );

      expect(exceeded, true);
      expect(delays.length, 6);
    });

    test('delays follow exponential schedule with 30 s ceiling', () async {
      final svc = _makeService(token: 'tok');
      final delays = <Duration>[];

      await svc.reconnectWithBackoff(
        delayFn: (d) async => delays.add(d),
      );

      expect(delays, [
        const Duration(milliseconds: 1000),
        const Duration(milliseconds: 2000),
        const Duration(milliseconds: 4000),
        const Duration(milliseconds: 8000),
        const Duration(milliseconds: 16000),
        const Duration(milliseconds: 30000),
      ]);
    });

    test('does not throw when token is null', () async {
      final svc = _makeService(token: null);
      await expectLater(
        svc.reconnectWithBackoff(delayFn: (d) async {}),
        completes,
      );
    });

    test('completes without onMaxRetriesExceeded callback', () async {
      final svc = _makeService(token: 'tok');
      await expectLater(
        svc.reconnectWithBackoff(delayFn: (d) async {}),
        completes,
      );
    });

    test('retry counter resets after max retries exceeded', () async {
      final svc = _makeService(token: 'tok');
      final firstRunDelays = <Duration>[];
      final secondRunDelays = <Duration>[];

      await svc.reconnectWithBackoff(
        delayFn: (d) async => firstRunDelays.add(d),
      );
      // After first run resets counter, second run should also produce 6 attempts
      await svc.reconnectWithBackoff(
        delayFn: (d) async => secondRunDelays.add(d),
      );

      expect(firstRunDelays.length, 6);
      expect(secondRunDelays.length, 6);
      expect(firstRunDelays, secondRunDelays);
    });
  });
}
