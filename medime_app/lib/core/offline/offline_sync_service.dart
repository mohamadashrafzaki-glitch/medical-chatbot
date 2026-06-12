import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../network/api_client.dart';
import '../notifications/notification_scheduler.dart';
import 'secure_store.dart';

/// Fetches fresh data from the backend and updates the encrypted local store.
///
/// Two execution modes:
/// - [runFullSync]: main-isolate sync via the registered ApiClient.
/// - [runInBackground]: static, self-contained, safe for WorkManager / FCM
///   background handlers. Creates its own Dio — no GetIt required.
class OfflineSyncService {
  OfflineSyncService._();
  static final OfflineSyncService instance = OfflineSyncService._();

  ApiClient? _api;

  void configure(ApiClient api) => _api = api;

  // ── Main-isolate sync ──────────────────────────────────────────────────────

  Future<void> runFullSync() async {
    await Future.wait([
      _syncProfile(),
      _syncMedications(),
    ]);
    await NotificationScheduler.instance.rescheduleFromStore();
  }

  Future<void> _syncProfile() async {
    if (_api == null) return;
    try {
      final response = await _api!.get('/profile');
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final store = await SecureStore.getInstance();
        await store.saveProfileJson(data);
      }
    } on DioException catch (e) {
      if (_isOffline(e)) {
        debugPrint('OfflineSyncService: profile sync skipped (offline)');
        return;
      }
      // Non-network errors (401 etc.) are silently swallowed — ApiClient
      // interceptor already handles token refresh and session expiry.
    } catch (e) {
      debugPrint('OfflineSyncService: profile sync error: $e');
    }
  }

  Future<void> _syncMedications() async {
    if (_api == null) return;
    try {
      final response = await _api!.get('/medications');
      final data = response.data;
      if (data is! Map) return;
      final meds = (data['medications'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final store = await SecureStore.getInstance();
      await store.saveMedications(meds);
    } on DioException catch (e) {
      if (_isOffline(e)) {
        debugPrint('OfflineSyncService: medication sync skipped (offline)');
        return;
      }
    } catch (e) {
      debugPrint('OfflineSyncService: medication sync error: $e');
    }
  }

  // ── Background-isolate sync ────────────────────────────────────────────────

  /// Self-contained sync suitable for WorkManager / FCM background handlers.
  /// Creates its own minimal [Dio] — does NOT require GetIt to be initialised.
  static Future<void> runInBackground({required String accessToken}) async {
    try {
      final dio = Dio(BaseOptions(
        baseUrl: ApiClient.baseUrl,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 20),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
      ));

      final store = await SecureStore.getInstance();

      await _bgSyncMedications(dio, store);
      await NotificationScheduler.rescheduleInBackground(store);
    } catch (e) {
      debugPrint('OfflineSyncService.runInBackground: $e');
    }
  }

  static Future<void> _bgSyncMedications(Dio dio, SecureStore store) async {
    try {
      final response = await dio.get('/medications');
      final data = response.data;
      if (data is! Map) return;
      final meds = (data['medications'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      await store.saveMedications(meds);
    } catch (_) {}
  }

  static bool _isOffline(DioException e) =>
      e.type == DioExceptionType.connectionError ||
      e.type == DioExceptionType.connectionTimeout ||
      e.type == DioExceptionType.receiveTimeout ||
      e.type == DioExceptionType.sendTimeout;
}
