import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';
import '../di/service_locator.dart';
import '../network/api_client.dart';
import '../utils/app_logger.dart';
import '../utils/device_id.dart';
import '../../background/entry_points.dart';
import '../../presentation/pages/auth/login_approval_prompt.dart';

class FcmService {
  static final _messaging = FirebaseMessaging.instance;
  static final _localNotifications = FlutterLocalNotificationsPlugin();
  static const _channelId = 'medime_notifications';
  static const _channelName = 'MediMe Notifications';

  static Future<void> initialize(ApiClient apiClient) async {
    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      // iOS: present notifications (banner/badge/sound) when app is in foreground
      if (!kIsWeb && Platform.isIOS) {
        await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      // Route silent (data-only) FCM pushes to the sync service.
      // firebaseMessagingBgHandler is defined in background/entry_points.dart
      // and registered with @pragma('vm:entry-point').
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBgHandler);

      // NotificationScheduler.initialize() (called from main.dart before
      // FcmService.initialize) already called _localNotifications.initialize()
      // with interactive callbacks. Skip re-initialisation here to preserve
      // those callbacks — calling initialize() twice would clear them.

      if (!kIsWeb && Platform.isAndroid) {
        const channel = AndroidNotificationChannel(
          _channelId,
          _channelName,
          importance: Importance.high,
        );
        await _localNotifications
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(channel);
      }

      // Show local notification for foreground messages
      FirebaseMessaging.onMessage.listen((message) {
        // Existing-device approver: surface an Approve/Deny prompt instead of
        // a passive notification when a new device requests sign-in approval.
        if (message.data['type'] == 'login_approval_requested') {
          _handleLoginApprovalMessage(message);
          return;
        }
        final notification = message.notification;
        if (notification == null) return;
        _localNotifications.show(
          notification.hashCode,
          notification.title,
          notification.body,
          NotificationDetails(
            android: AndroidNotificationDetails(
              _channelId,
              _channelName,
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: const DarwinNotificationDetails(),
          ),
        );
      });

      // Route on tap — app in background
      FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageTap);

      // Route on tap — app was terminated
      final initial = await _messaging.getInitialMessage();
      if (initial != null) _handleMessageTap(initial);

      await _registerToken(apiClient);
      _messaging.onTokenRefresh.listen((_) => _registerToken(apiClient));
    } catch (e) {
      // Graceful degradation if Firebase is not yet configured
      log.w('FCM init skipped', error: e);
    }
  }

  /// Surfaces the Approve/Deny prompt using the router's navigator context.
  /// Safe to call from FCM callbacks (no widget BuildContext of our own).
  static void _handleLoginApprovalMessage(RemoteMessage message) {
    try {
      final ctx = getIt<GoRouter>()
          .routerDelegate
          .navigatorKey
          .currentContext;
      if (ctx == null) return; // app not mounted (e.g. cold start) — skip
      final data = message.data;
      showLoginApprovalPrompt(
        ctx,
        approvalId: (data['approvalId'] as String?) ?? '',
        ip: data['ip'] as String?,
        userAgent: data['userAgent'] as String?,
        createdAt: data['createdAt'] as String?,
      );
    } catch (e) {
      debugPrint('Login-approval prompt skipped: $e');
    }
  }

  static void _handleMessageTap(RemoteMessage message) {
    final type = message.data['type'] as String? ?? '';
    if (type == 'login_approval_requested') {
      _handleLoginApprovalMessage(message);
      return;
    }
    final route = switch (type) {
      'appointments' => '/appointments',
      'lab_result'   => '/lab-results',
      'referral'     => '/lab-results',
      'prescription' => '/medications',
      'followup'     => '/appointments',
      _              => '/notifications',
    };
    try {
      getIt<GoRouter>().go(route);
    } catch (e) {
      // Notification tap must never crash the app (e.g. DI not yet ready).
      debugPrint('FCM tap navigation skipped: $e');
    }
  }

  /// Re-registers the device's FCM token with the backend. Called after every
  /// successful login/MFA/approval — initialize() only runs at app start, which
  /// 401s on a logged-out cold start and leaves users.fcm_token NULL until the
  /// next restart (lost login-approval pushes).
  static Future<void> registerToken(ApiClient apiClient) => _registerToken(apiClient);

  static Future<void> _registerToken(ApiClient apiClient) async {
    try {
      final token = await _messaging.getToken();
      if (token == null) return;
      // deviceId lets the backend store the token on this device's session row,
      // so login-approval pushes can target the OTHER devices specifically.
      String? deviceId;
      try {
        deviceId = await getDeviceId();
      } catch (_) {}
      await apiClient.put('/users/fcm-token', data: {
        'fcmToken': token,
        if (deviceId != null) 'deviceId': deviceId,
      });
    } catch (e) {
      // 401 on a logged-out cold start is expected; login re-registers via
      // AuthBloc._registerFcm. Never let FCM failures break auth flows.
      debugPrint('FCM token registration failed: $e');
    }
  }
}
