import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../storage/token_storage.dart';

/// Stable per-install device identity (BUG-APP-019/B3).
///
/// The backend's per-device session model (POST /auth/login, /auth/mfa/verify,
/// /auth/refresh) accepts an optional `deviceId`; when it matches a live
/// session the device-approval gate is skipped and that session row is
/// replaced. This provider guarantees one stable UUID v4 per app install:
/// read from secure storage once per process, generated + persisted on first
/// launch.
class DeviceIdProvider {
  DeviceIdProvider._();

  static const String _storageKey = 'device_id';
  // Shared instance — identical options to every other token-path read/write
  // (BUG-APP-REFRESH-STORAGE-001).
  static const FlutterSecureStorage _storage = tokenStorage;

  /// In-flight/completed lookup shared by all callers so secure storage is
  /// read at most once per process (and concurrent first calls can't race
  /// into generating two different IDs).
  static Future<String>? _inFlight;

  static Future<String> get() {
    return _inFlight ??= _load().onError<Object>((error, stackTrace) {
      // Failed lookups must not be cached — let the next caller retry.
      _inFlight = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  static Future<String> _load() async {
    final stored = await _storage.read(key: _storageKey);
    if (stored != null && stored.isNotEmpty) return stored;
    final id = _generateUuidV4();
    await _storage.write(key: _storageKey, value: id);
    return id;
  }

  /// Test-only: clears the process-level cache so each test starts fresh.
  @visibleForTesting
  static void resetCache() => _inFlight = null;

  /// RFC 4122 UUID v4 from a cryptographically secure source —
  /// standard 8-4-4-4-12 lowercase hex with version/variant bits set.
  static String _generateUuidV4() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant
    final hex =
        bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }
}

/// Convenience top-level accessor used by repositories and ApiClient.
Future<String> getDeviceId() => DeviceIdProvider.get();
