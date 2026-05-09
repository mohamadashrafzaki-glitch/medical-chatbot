import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'api_client.dart';

class SocketService {
  IO.Socket? _socket;
  static const _storage = FlutterSecureStorage();

  // Derive server URL from API base (strip the /api suffix)
  final String _serverUrl =
      ApiClient.baseUrl.replaceAll(RegExp(r'/api$'), '');

  Future<void> connect() async {
    if (_socket?.connected == true) return;
    final token = await _storage.read(key: 'access_token');
    if (token == null) return;

    _socket = IO.io(
      _serverUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .build(),
    );
    _socket!.connect();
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
