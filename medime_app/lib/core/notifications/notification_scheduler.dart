import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../offline/secure_store.dart';

/// Medication-reminder channel. Separate from the FCM push channel so users
/// can control medication alerts independently in OS settings.
const _kMedChannel = AndroidNotificationChannel(
  'medime_medications',
  'Medication Reminders',
  description: 'Precise daily medication dose alerts',
  importance: Importance.max,
  playSound: true,
  enableVibration: true,
);

/// Stable notification ID base for scheduler-managed alarms.
/// FCM-displayed notifications use [notification.hashCode], which is unlikely
/// to land above 10 000, but we offset to eliminate any collision risk.
const _kIdBase = 10000;
const _kSnoozeOffset = 500000;

final _plugin = FlutterLocalNotificationsPlugin();

/// Schedules and cancels native OS alarms for medication reminders.
///
/// All scheduled times are expressed as wall-clock HH:mm in the IANA timezone
/// stored at scheduling time, so DST transitions never shift a dose time.
class NotificationScheduler {
  NotificationScheduler._();
  static final NotificationScheduler instance = NotificationScheduler._();

  static bool _pluginInitialized = false;

  // ── One-time setup (call from main()) ─────────────────────────────────────

  static Future<void> initialize() async {
    tz_data.initializeTimeZones();

    final deviceTz = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(deviceTz));

    // Persist timezone so background isolates can resolve it without
    // calling FlutterTimezone (which needs the full platform channel).
    final store = await SecureStore.getInstance();
    await store.saveDeviceTimezone(deviceTz);

    await _initPlugin();

    if (!kIsWeb) {
      // Create medication channel on Android.
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_kMedChannel);

      // Request exact-alarm permission (Android 12+).
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestExactAlarmsPermission();

      // Register iOS notification categories for interactive action buttons.
      await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    }
  }

  /// Initialises the plugin with interactive callbacks.
  /// [onAction] is called when the user taps a notification action while the
  /// app is in the foreground. Background actions are routed to
  /// [notificationActionBgCallback] via [onDidReceiveBackgroundNotificationResponse].
  static Future<void> _initPlugin({
    void Function(NotificationResponse)? onAction,
  }) async {
    if (_pluginInitialized) return;
    await _plugin.initialize(
      InitializationSettings(
        android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          notificationCategories: [_iosMedCategory()],
        ),
      ),
      onDidReceiveNotificationResponse: onAction,
      onDidReceiveBackgroundNotificationResponse:
          notificationActionBgCallback,
    );
    _pluginInitialized = true;
  }

  static DarwinNotificationCategory _iosMedCategory() =>
      DarwinNotificationCategory(
        'MEDICATION_REMINDER',
        actions: [
          DarwinNotificationAction.plain(
            'mark_taken',
            'Mark Taken',
            options: {DarwinNotificationActionOption.destructive},
          ),
          DarwinNotificationAction.plain('snooze_15', 'Snooze 15 min'),
        ],
      );

  // ── Schedule from SecureStore (main isolate) ───────────────────────────────

  Future<void> rescheduleFromStore() async {
    final store = await SecureStore.getInstance();
    final meds = await store.readMedications();
    await _reschedule(store, meds);
  }

  // ── Reschedule from background isolate (no platform-channel TZ lookup) ─────

  static Future<void> rescheduleInBackground(SecureStore store) async {
    tz_data.initializeTimeZones();
    final tzName = await store.readDeviceTimezone() ?? 'UTC';
    try {
      tz.setLocalLocation(tz.getLocation(tzName));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    await _initPlugin(); // minimal init, no foreground callback

    final meds = await store.readMedications();
    await _reschedule(store, meds);
  }

  // ── Core scheduling logic ──────────────────────────────────────────────────

  static Future<void> _reschedule(
    SecureStore store,
    List<Map<String, dynamic>> meds,
  ) async {
    // Cancel only previously-scheduled medication alarms (not FCM alerts).
    final oldIds = await store.readScheduledNotifIds();
    for (final id in oldIds) {
      await _plugin.cancel(id);
    }

    final scheduledIds = <int>[];

    for (final med in meds) {
      final medId = med['id'] as String? ?? '';
      final name = med['name'] as String? ?? 'Medication';
      final dosage = med['dosage'] as String? ?? '';
      final times = _parseScheduleTimes(med);

      for (var i = 0; i < times.length; i++) {
        final time = times[i];
        final id = _notifId(medId, i);
        try {
          await _scheduleDaily(
            id: id,
            title: 'Time to take $name',
            body: dosage.isNotEmpty ? dosage : name,
            timeHhmm: time,
            payload: jsonEncode({'medId': medId, 'name': name, 'dosage': dosage}),
          );
          scheduledIds.add(id);
        } catch (e) {
          debugPrint('NotificationScheduler: failed to schedule $name at $time: $e');
        }
      }
    }

    await store.saveScheduledNotifIds(scheduledIds);
  }

  static Future<void> _scheduleDaily({
    required int id,
    required String title,
    required String body,
    required String timeHhmm,
    required String payload,
  }) async {
    final parts = timeHhmm.split(':');
    if (parts.length < 2) return;
    final hour   = int.tryParse(parts[0]) ?? 0;
    final minute = int.tryParse(parts[1]) ?? 0;

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduled,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _kMedChannel.id,
          _kMedChannel.name,
          importance: Importance.max,
          priority: Priority.high,
          actions: const [
            AndroidNotificationAction(
              'mark_taken',
              'Mark Taken',
              showsUserInterface: false,
              cancelNotification: true,
            ),
            AndroidNotificationAction(
              'snooze_15',
              'Snooze 15 min',
              showsUserInterface: false,
            ),
          ],
        ),
        iOS: const DarwinNotificationDetails(
          categoryIdentifier: 'MEDICATION_REMINDER',
          interruptionLevel: InterruptionLevel.timeSensitive,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      // Daily repeat at the same wall-clock time (DST-safe).
      matchDateTimeComponents: DateTimeComponents.time,
      payload: payload,
    );
  }

  // ── Snooze (called from action handler) ───────────────────────────────────

  static Future<void> scheduleSnooze({
    required int originalId,
    required String payload,
    int snoozeMinutes = 15,
  }) async {
    await _initPlugin();
    tz_data.initializeTimeZones();

    final snoozeTime =
        tz.TZDateTime.now(tz.UTC).add(Duration(minutes: snoozeMinutes));

    Map<String, dynamic> data = {};
    try {
      data = jsonDecode(payload) as Map<String, dynamic>;
    } catch (_) {}

    final name   = data['name']   as String? ?? 'Medication';
    final dosage = data['dosage'] as String? ?? '';

    await _plugin.zonedSchedule(
      originalId + _kSnoozeOffset,
      '⏰ Snoozed: $name',
      dosage.isNotEmpty ? dosage : name,
      snoozeTime,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'medime_medications',
          'Medication Reminders',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(
          interruptionLevel: InterruptionLevel.timeSensitive,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload,
    );
  }

  // ── Utilities ─────────────────────────────────────────────────────────────

  /// FNV-1a hash for stable, deterministic notification IDs across launches.
  static int _notifId(String medId, int timeIndex) {
    var hash = 2166136261;
    for (final byte in medId.codeUnits) {
      hash ^= byte;
      hash = (hash * 16777619) & 0xFFFFFFFF;
    }
    return ((hash + timeIndex) & 0x7FFFFFFF) + _kIdBase;
  }

  static List<String> _parseScheduleTimes(Map<String, dynamic> med) {
    // The API field is schedule_times: ["08:00", "14:00"]
    final raw = med['schedule_times'] ?? med['scheduleTimes'];
    if (raw is List) {
      return raw.whereType<String>().toList();
    }
    return [];
  }
}

// ── Background notification action callback ────────────────────────────────
// Must be a top-level function so @pragma('vm:entry-point') keeps it in the
// AOT build. Runs in a background isolate when the app is not in the foreground.

@pragma('vm:entry-point')
void notificationActionBgCallback(NotificationResponse response) {
  Future(() async {
    final actionId = response.actionId ?? '';
    final payload  = response.payload ?? '';
    final notifId  = response.id ?? 0;

    if (actionId.isEmpty) return;

    switch (actionId) {
      case 'mark_taken':
        await _plugin.cancel(notifId);
      case 'snooze_15':
        await _plugin.cancel(notifId);
        if (payload.isNotEmpty) {
          await NotificationScheduler.scheduleSnooze(
            originalId: notifId,
            payload: payload,
          );
        }
    }
  });
}
