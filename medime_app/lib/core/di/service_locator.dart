import 'dart:ui';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../network/api_client.dart';
import '../network/socket_service.dart';
import '../offline/offline_sync_service.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/user_repository.dart';
import '../../data/repositories/doctor_repository.dart';
import '../../data/repositories/medication_repository.dart';
import '../../data/repositories/schedule_repository.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/family_repository.dart';
import '../../data/repositories/report_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../../presentation/blocs/auth/auth_bloc.dart';
import '../../presentation/blocs/locale/locale_bloc.dart';
import '../../presentation/blocs/theme/theme_cubit.dart';

final getIt = GetIt.instance;

Future<void> setupServiceLocator() async {
  // Core
  getIt.registerLazySingleton(() => ApiClient());
  // Inject the singleton ApiClient so socket auth-recovery reuses the
  // singleton-guarded refreshSession() path instead of a fresh client.
  getIt.registerLazySingleton(() => SocketService(apiClient: getIt<ApiClient>()));

  // Repositories
  getIt.registerLazySingleton(() => AuthRepository(getIt()));
  getIt.registerLazySingleton(() => UserRepository(getIt()));
  getIt.registerLazySingleton(() => DoctorRepository(getIt()));
  getIt.registerLazySingleton(() => MedicationRepository(getIt()));
  getIt.registerLazySingleton(() => LifestyleRepository(getIt()));
  getIt.registerLazySingleton(() => ScheduleRepository(getIt()));
  getIt.registerLazySingleton(() => ChatRepository(getIt()));
  getIt.registerLazySingleton(() => FamilyRepository(getIt()));
  getIt.registerLazySingleton(() => ReportRepository(getIt()));
  getIt.registerLazySingleton(() => NotificationRepository(getIt()));

  // Offline sync — wire ApiClient after DI is set up
  OfflineSyncService.instance.configure(getIt<ApiClient>());

  // BLoCs
  getIt.registerLazySingleton(() => AuthBloc(getIt()));

  // Read saved locale synchronously before registering the bloc so the bloc
  // is constructed with the correct initial state and never emits a spurious
  // 'en' state that would trigger an extra BlocBuilder rebuild (and a
  // GoRouter redirect re-evaluation) on every app launch.
  final prefs = await SharedPreferences.getInstance();
  final systemLang = PlatformDispatcher.instance.locale.languageCode;
  final savedLang = prefs.getString('language') ?? (const ['en', 'ar'].contains(systemLang) ? systemLang : 'en');
  getIt.registerLazySingleton(() => LocaleBloc(initialLang: savedLang));

  final savedTheme = ThemeCubit.modeFromString(prefs.getString('theme_mode'));
  getIt.registerLazySingleton(() => ThemeCubit(initial: savedTheme));

  // When token refresh fails, kick the BLoC so it re-checks auth and redirects to login.
  ApiClient.onSessionExpired = () => getIt<AuthBloc>().add(CheckAuthStatus());
}
