import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';
import '../core/offline/offline_sync_service.dart';
import '../core/storage/token_storage.dart';
import '../firebase_options.dart';

/// WorkManager task identifier for the periodic background sync.
const kPeriodicSyncTask = 'medime.periodic_sync';

// ── WorkManager callback dispatcher ───────────────────────────────────────────
// Runs in a separate Dart isolate — GetIt is NOT initialised here.
// @pragma keeps the function in the AOT release build (otherwise tree-shaken).

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();

    if (taskName == kPeriodicSyncTask) {
      // Shared instance so this background isolate reads tokens written by the
      // main isolate under identical options (BUG-APP-REFRESH-STORAGE-001).
      final token = await tokenStorage.read(key: 'access_token');
      if (token == null) return true; // not logged in — skip, don't retry

      await OfflineSyncService.runInBackground(accessToken: token);
    }

    return true; // returning false triggers an automatic WorkManager retry
  });
}

// ── FCM silent-push background handler ────────────────────────────────────────
// Firebase requires this to be a top-level function registered BEFORE runApp.
// Handles data-only (silent) pushes when the app is killed or backgrounded.

@pragma('vm:entry-point')
Future<void> firebaseMessagingBgHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (_) {
    // Already initialised or Firebase not configured — safe to continue.
  }

  // Only process data-only (silent) pushes. UI pushes are handled by the OS.
  if (message.notification != null) return;

  final type = message.data['type'] as String? ?? '';
  if (type != 'sync' && type != 'medication_update' && type != 'profile_update') {
    return; // not a sync-intent push
  }

  // Shared instance — identical options to the main isolate's writes
  // (BUG-APP-REFRESH-STORAGE-001).
  final token = await tokenStorage.read(key: 'access_token');
  if (token == null) return;

  await OfflineSyncService.runInBackground(accessToken: token);
}
