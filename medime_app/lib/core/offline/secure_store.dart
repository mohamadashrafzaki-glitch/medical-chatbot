import 'dart:convert';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../data/models/user_profile_dto.dart';

/// Encrypted local store for PHI data using Hive + AES-256.
///
/// The 32-byte encryption key is generated once and stored in
/// hardware-backed secure storage (Android Keystore / iOS Secure Enclave).
/// All box operations use this key via [HiveAesCipher].
///
/// Note: Hive does not support concurrent multi-isolate access to the same
/// box. Background isolates (WorkManager / FCM handler) should open the box,
/// complete their work quickly, and not hold it open. In practice this is
/// safe because background isolates only run when the main isolate is
/// suspended or terminated.
class SecureStore {
  SecureStore._(this._box);

  static SecureStore? _instance;

  static const _keyAlias = 'medime_phi_key_v1';
  static const _boxName  = 'medime_secure_phi';

  // ── Box entry keys ─────────────────────────────────────────────────────────
  static const _kProfile       = 'user_profile';
  static const _kMedications   = 'medications';
  static const _kTriageLogs    = 'triage_logs';
  static const _kNotifIds      = 'scheduled_notif_ids';
  static const _kDeviceTz      = 'device_iana_tz';

  final Box<String> _box;

  // ── Initialisation ─────────────────────────────────────────────────────────

  static Future<SecureStore> getInstance() async {
    if (_instance != null) return _instance!;
    try {
      await Hive.initFlutter();
    } catch (_) {
      // Already initialised — safe to ignore.
    }
    final key = await _getOrCreateKey();
    final box = await Hive.openBox<String>(
      _boxName,
      encryptionCipher: HiveAesCipher(key),
    );
    _instance = SecureStore._(box);
    return _instance!;
  }

  // ── Key management ─────────────────────────────────────────────────────────

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  static Future<List<int>> _getOrCreateKey() async {
    final existing = await _storage.read(key: _keyAlias);
    if (existing != null) {
      return existing.split(',').map(int.parse).toList();
    }
    final rng = Random.secure();
    final key = List<int>.generate(32, (_) => rng.nextInt(256));
    await _storage.write(key: _keyAlias, value: key.join(','));
    return key;
  }

  // ── User profile ───────────────────────────────────────────────────────────

  Future<void> saveProfile(UserProfileDto profile) async {
    await _box.put(_kProfile, jsonEncode(profile.toJson()));
  }

  /// Saves a raw profile JSON map — used by [OfflineSyncService] which works
  /// with the API response directly rather than a parsed DTO.
  Future<void> saveProfileJson(Map<String, dynamic> json) async {
    await _box.put(_kProfile, jsonEncode(json));
  }

  Future<UserProfileDto?> readProfile() {
    final raw = _box.get(_kProfile);
    if (raw == null) return Future.value(null);
    try {
      return Future.value(
        UserProfileDto.fromJson(jsonDecode(raw) as Map<String, dynamic>),
      );
    } catch (_) {
      return Future.value(null);
    }
  }

  // ── Medications ────────────────────────────────────────────────────────────

  Future<void> saveMedications(List<Map<String, dynamic>> meds) async {
    await _box.put(_kMedications, jsonEncode(meds));
  }

  Future<List<Map<String, dynamic>>> readMedications() {
    final raw = _box.get(_kMedications);
    if (raw == null) return Future.value([]);
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return Future.value(
        list.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      );
    } catch (_) {
      return Future.value([]);
    }
  }

  // ── Triage logs ────────────────────────────────────────────────────────────

  Future<void> appendTriageLog(Map<String, dynamic> log) async {
    final existing = await readTriageLogs();
    existing.add(log);
    // Keep last 100 logs to bound storage use.
    final trimmed = existing.length > 100
        ? existing.sublist(existing.length - 100)
        : existing;
    await _box.put(_kTriageLogs, jsonEncode(trimmed));
  }

  Future<List<Map<String, dynamic>>> readTriageLogs() {
    final raw = _box.get(_kTriageLogs);
    if (raw == null) return Future.value([]);
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return Future.value(
        list.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      );
    } catch (_) {
      return Future.value([]);
    }
  }

  // ── Notification ID tracking ───────────────────────────────────────────────

  Future<void> saveScheduledNotifIds(List<int> ids) async {
    await _box.put(_kNotifIds, jsonEncode(ids));
  }

  Future<List<int>> readScheduledNotifIds() {
    final raw = _box.get(_kNotifIds);
    if (raw == null) return Future.value([]);
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return Future.value(list.map((e) => e as int).toList());
    } catch (_) {
      return Future.value([]);
    }
  }

  // ── Device timezone ────────────────────────────────────────────────────────

  Future<void> saveDeviceTimezone(String ianaName) async {
    await _box.put(_kDeviceTz, ianaName);
  }

  Future<String?> readDeviceTimezone() {
    return Future.value(_box.get(_kDeviceTz));
  }

  // ── Auth cleanup ───────────────────────────────────────────────────────────

  /// Removes auth-related entries on logout/session expiry.
  /// Retains medication and triage data so they survive re-login.
  Future<void> clearAuthData() => _box.delete(_kProfile);

  Future<void> clearAll() => _box.clear();

  // ── Test helpers ──────────────────────────────────────────────────────────

  static void resetForTest() => _instance = null;
}
