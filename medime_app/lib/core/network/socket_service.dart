import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'api_client.dart';

class SocketService {
  io.Socket? _socket;

  final Future<String?> Function() _tokenProvider;
  final String _serverUrl;

  /// Exponential back-off constants.
  ///
  /// Formula: min([_kBaseDelayMs] × 2ⁿ, [_kMaxBackoffMs]) where n is the
  /// zero-based attempt counter.
  ///
  /// | Attempt | Delay           |
  /// |---------|-----------------|
  /// | 0       |  1 s            |
  /// | 1       |  2 s            |
  /// | 2       |  4 s            |
  /// | 3       |  8 s            |
  /// | 4       | 16 s            |
  /// | 5+      | 30 s ← ceiling  |
  ///
  /// Hard ceiling: [_kMaxBackoffMs] = 30 000 ms (30 s).
  /// After [_kMaxRetries] failed attempts [reconnectWithBackoff] gives up.
  static const int _kBaseDelayMs = 1000;
  static const int _kMaxBackoffMs = 30000;
  static const int _kMaxRetries = 6;

  int _retryAttempt = 0;

  SocketService({
    Future<String?> Function()? tokenProvider,
    String? serverUrl,
  })  : _tokenProvider = tokenProvider ??
            (() => const FlutterSecureStorage().read(key: 'access_token')),
        _serverUrl =
            serverUrl ?? ApiClient.baseUrl.replaceAll(RegExp(r'/api$'), '');

  Future<void> connect() async {
    if (_socket?.connected == true) return;
    final token = await _tokenProvider();
    if (token == null) return;

    _socket = io.io(
      _serverUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .build(),
    );
    _socket!.connect();
  }

  /// Disconnects and immediately reconnects, re-reading the token from storage.
  Future<void> reconnect() async {
    disconnect();
    await connect();
  }

  /// Computes the back-off delay for a given zero-based [attempt] number.
  ///
  /// Returns [_kBaseDelayMs] × 2ⁿ, capped at [_kMaxBackoffMs] (30 s).
  static Duration computeBackoffDelay(int attempt) {
    final ms = (_kBaseDelayMs * (1 << attempt)).clamp(0, _kMaxBackoffMs);
    return Duration(milliseconds: ms);
  }

  /// Reconnects with exponential back-off.
  ///
  /// Retries up to [_kMaxRetries] (6) times.  Each attempt waits
  /// [computeBackoffDelay] before trying; on success the retry counter resets.
  /// When all retries are exhausted, [onMaxRetriesExceeded] is called (if
  /// provided) and the method returns.
  ///
  /// Pass [delayFn] in tests to skip real sleeping:
  /// ```dart
  /// await svc.reconnectWithBackoff(delayFn: (d) async {});
  /// ```
  Future<void> reconnectWithBackoff({
    void Function()? onMaxRetriesExceeded,
    Future<void> Function(Duration)? delayFn,
  }) async {
    final sleep = delayFn ?? Future.delayed;

    while (true) {
      if (_retryAttempt >= _kMaxRetries) {
        onMaxRetriesExceeded?.call();
        _retryAttempt = 0;
        return;
      }

      final delay = computeBackoffDelay(_retryAttempt);
      _retryAttempt++;
      await sleep(delay);

      disconnect();
      await connect();

      if (isConnected) {
        _retryAttempt = 0;
        return;
      }
    }
  }

  void on(String event, Function(dynamic) handler) {
    _socket?.on(event, handler);
  }

  void off(String event) {
    _socket?.off(event);
  }

  void disconnect() {
    _socket?.disconnect();
    _socket = null;
  }

  bool get isConnected => _socket?.connected ?? false;
}
