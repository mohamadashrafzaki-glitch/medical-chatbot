import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Single shared [FlutterSecureStorage] instance for the entire auth token
/// path (access_token / refresh_token / device_id).
///
/// BUG-APP-REFRESH-STORAGE-001: previously seven independent call sites each
/// constructed a BARE `const FlutterSecureStorage()` with no [AndroidOptions].
/// On release Android that defaults to the legacy per-key KeyStore mode, which
/// intermittently returns null reads minutes after a write — the request then
/// goes out with no Authorization header and the backend answers 401
/// "Access token required". Because writes and reads must use IDENTICAL
/// options, EVERY site on the token path now shares THIS one instance.
///
/// Options:
///  - `encryptedSharedPreferences: true` — modern EncryptedSharedPreferences
///    backend (stable reads across process restarts on release builds).
///  - `resetOnError: true` — if the keystore entry is ever corrupted, clear it
///    instead of throwing forever (forces a one-time re-login, never a hang).
///  - iOS `first_unlock_this_device` — readable after first unlock, not synced
///    to other devices.
///
/// NOTE: switching storage mode invalidates tokens written under the old bare
/// config, so existing installs re-login ONCE after this ships. Expected.
const FlutterSecureStorage tokenStorage = FlutterSecureStorage(
  aOptions: AndroidOptions(
    encryptedSharedPreferences: true,
    resetOnError: true,
  ),
  iOptions: IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  ),
);
