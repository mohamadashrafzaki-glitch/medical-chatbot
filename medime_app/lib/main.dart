import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:workmanager/workmanager.dart';
import 'firebase_options.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'background/entry_points.dart';
import 'core/di/service_locator.dart';
import 'core/l10n/app_localizations.dart';
import 'core/network/api_client.dart';
import 'core/notifications/notification_scheduler.dart';
import 'core/router/app_router.dart';
import 'core/services/fcm_service.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/app_logger.dart';
import 'presentation/blocs/auth/auth_bloc.dart';
import 'presentation/blocs/locale/locale_bloc.dart';
import 'presentation/blocs/theme/theme_cubit.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase init — requires google-services.json (Android) and
  // GoogleService-Info.plist (iOS). See FIREBASE_SETUP.md.
  // Wrapped in try/catch so the app runs without Firebase during dev.
  // Under the integration_test harness the IntegrationTestWidgetsFlutterBinding
  // owns FlutterError.onError / PlatformDispatcher.onError; if Firebase init
  // succeeds and we reassign them to the Crashlytics recorders we clobber the
  // binding's reporter, leaving `_pendingExceptionDetails` null and tripping
  // binding.dart's assertion on the next uncaught async error. Skip the
  // Crashlytics handler takeover when the harness sets INTEGRATION_TEST=true.
  const isIntegrationTest =
      bool.fromEnvironment('INTEGRATION_TEST', defaultValue: false);
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    if (!isIntegrationTest) {
      FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (e, s) {
        FirebaseCrashlytics.instance.recordError(e, s, fatal: true);
        return true;
      };
    }
  } catch (e) {
    log.w('Firebase init skipped', error: e);
  }

  // Interactive local notification setup (medication reminders + action buttons).
  // Must run before runApp so the background action callback is registered
  // before FcmService.initialize() runs in the post-frame callback.
  try {
    await NotificationScheduler.initialize();
  } catch (e) {
    log.w('NotificationScheduler init skipped', error: e);
  }

  // WorkManager periodic background sync (15 min on Android; BGAppRefresh on iOS).
  // callbackDispatcher is defined in background/entry_points.dart.
  try {
    await Workmanager().initialize(callbackDispatcher, isInDebugMode: false);
    await Workmanager().registerPeriodicTask(
      kPeriodicSyncTask,
      kPeriodicSyncTask,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.keep,
    );
  } catch (e) {
    log.w('WorkManager init skipped', error: e);
  }

  try {
    await setupServiceLocator();
    getIt.registerSingleton<GoRouter>(AppRouter.router);
  } catch (e) {
    log.e('Service locator init error', error: e);
  }

  runApp(const MediMeApp());

  // FCM init is deferred until AFTER the first frame so it never blocks
  // first paint (cold-start perf). Fire-and-forget with its own try/catch
  // fence + a 4s timeout. Silently no-ops if Firebase is not configured.
  // Integration tests pass --dart-define=SKIP_FCM=true to avoid the
  // POST_NOTIFICATIONS runtime permission dialog blocking the test.
  // Reschedule medication alarms after every cold start (covers device reboots
  // where AlarmManager alarms are cleared but SecureStore data survives).
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    try {
      await NotificationScheduler.instance.rescheduleFromStore();
    } catch (e) {
      log.w('Notification reschedule skipped', error: e);
    }
  });

  const skipFcm = bool.fromEnvironment('SKIP_FCM', defaultValue: false);
  if (!skipFcm) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final apiClient = getIt<ApiClient>();
        await FcmService.initialize(apiClient).timeout(
          const Duration(seconds: 4),
          onTimeout: () => log.w('FCM init timed out — continuing'),
        );
      } catch (e) {
        log.w('FCM init skipped', error: e);
      }
    });
  }
}

class MediMeApp extends StatelessWidget {
  const MediMeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        // lazy: false — BlocProvider.create is lazy by default, so CheckAuthStatus
        // was never dispatched at cold start (the router reads the bloc via getIt,
        // bypassing create). Auto-login depends on this firing immediately.
        BlocProvider(
            lazy: false,
            create: (_) => getIt<AuthBloc>()..add(CheckAuthStatus())),
        BlocProvider(create: (_) => getIt<LocaleBloc>()),
        BlocProvider(create: (_) => getIt<ThemeCubit>()),
      ],
      child: BlocBuilder<LocaleBloc, LocaleState>(
        builder: (context, localeState) {
          return BlocBuilder<ThemeCubit, ThemeState>(
            builder: (context, themeState) {
              return MaterialApp.router(
                title: 'MediMe',
                debugShowCheckedModeBanner: false,
                theme: AppTheme.lightTheme,
                darkTheme: AppTheme.darkTheme,
                themeMode: ThemeMode.light,
                locale: localeState.locale,
                supportedLocales: const [Locale('en'), Locale('ar')],
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                routerConfig: AppRouter.router,
              );
            },
          );
        },
      ),
    );
  }
}
