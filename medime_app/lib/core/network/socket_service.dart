import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'api_client.dart';

class SocketService {
  io.Socket? _socket;

  final Future<String?> Function() _tokenProvider;
  final String _serverUrl;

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
