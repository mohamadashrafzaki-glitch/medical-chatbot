import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'api_client.dart';

class SocketService {
  io.Socket? _socket;

  final Future<String?> Function() _tokenProvider;
  final String _serverUrl;

  /// Used to refresh an expired access token and to signal definitive session
  /// expiry. Injected via [service_locator] so we reuse the singleton-guarded
  /// refresh path (never construct a fresh ApiClient here).
  final ApiClient _apiClient;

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

  /// Single in-flight reconnect guard. Multiple `connect_error`/`disconnect`
  /// events can fire in quick succession (Socket.IO emits several during a
  /// failed handshake); without this flag they would each kick off an
  /// independent refresh+backoff loop and fight each other.
  bool _reconnecting = false;

  SocketService({
    ApiClient? apiClient,
    Future<String?> Function()? tokenProvider,
    String? serverUrl,
  })  : _apiClient = apiClient ?? ApiClient(),
        _tokenProvider = tokenProvider ??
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

    _registerLifecycleHandlers(_socket!);
    _socket!.connect();
  }

  /// Wires the connection-lifecycle listeners that recover from an expired
  /// access token mid-session. The backend rejects an expired JWT in the
  /// handshake (`io.use` → `Invalid or expired token`), which surfaces here as
  /// a `connect_error`/`error`; a server-initiated `disconnect` carries the
  /// same reasons. On any auth-shaped failure we trigger the refresh+backoff
  /// recovery exactly once at a time.
  void _registerLifecycleHandlers(io.Socket socket) {
    socket.onConnect((_) {
      // A clean connection means recovery (if any) succeeded — reset state so
      // the next outage starts its back-off from 1 s again.
      _retryAttempt = 0;
    });
    socket.onConnectError((data) => _handlePossibleAuthFailure(data));
    socket.onError((data) => _handlePossibleAuthFailure(data));
    socket.onDisconnect((reason) {
      // Socket.IO only auto-reconnects on transport drops, not on a
      // server-side `io.use` rejection. Treat a server-initiated disconnect
      // (e.g. 'io server disconnect') as a likely auth expiry and recover.
      if (reason == 'io server disconnect') {
        _handlePossibleAuthFailure(reason);
      }
    });
  }

  /// Returns true when [data] looks like an authentication/authorisation
  /// rejection rather than a plain network/transport hiccup. The backend
  /// returns the strings `Invalid or expired token` and `Authentication
  /// required`; Socket.IO wraps them on the client side, so we match loosely.
  bool _isAuthFailure(dynamic data) {
    final text = data?.toString().toLowerCase() ?? '';
    return text.contains('token') ||
        text.contains('auth') ||
        text.contains('jwt') ||
        text.contains('unauthorized') ||
        text.contains('server disconnect');
  }

  /// Entry point for every lifecycle error. Filters out non-auth transport
  /// errors (Socket.IO handles those itself) and starts a single guarded
  /// recovery for auth failures.
  void _handlePossibleAuthFailure(dynamic data) {
    if (!_isAuthFailure(data)) return;
    if (_reconnecting) return;
    // Fire-and-forget: lifecycle callbacks are synchronous void handlers.
    _recoverFromAuthFailure();
  }

  /// Refreshes the expired token, re-arms the socket with the fresh token, and
  /// reconnects with exponential back-off. If the refresh token itself is
  /// rejected, stops retrying and fires [ApiClient.onSessionExpired]. Guarded
  /// by [_reconnecting] so only one recovery runs at a time.
  Future<void> _recoverFromAuthFailure() async {
    if (_reconnecting) return;
    _reconnecting = true;
    try {
      bool refreshed;
      try {
        refreshed = await _apiClient.refreshSession();
      } catch (_) {
        // Network failure during refresh (timeout/connection/5xx): tokens are
        // preserved by ApiClient. Don't sign the user out — let the next
        // lifecycle event retry once connectivity returns.
        return;
      }

      if (!refreshed) {
        // Refresh token rejected (or absent). ApiClient already wiped tokens
        // and fired onSessionExpired inside refreshSession(); do NOT loop.
        return;
      }

      await reconnectWithBackoff(
        onMaxRetriesExceeded: () => ApiClient.onSessionExpired?.call(),
      );
    } finally {
      _reconnecting = false;
    }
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
