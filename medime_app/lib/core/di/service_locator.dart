import 'package:get_it/get_it.dart';
import '../network/api_client.dart';
import '../network/socket_service.dart';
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

final getIt = GetIt.instance;

Future<void> setupServiceLocator() async {
  // Core
  getIt.registerLazySingleton(() => ApiClient());
  getIt.registerLazySingleton(() => SocketService());

  // Repositories
  getIt.registerLazySingleton(() => AuthRepository(getIt()));
  getIt.registerLazySingleton(() => UserRepository(getIt()));
  getIt.registerLazySingleton(() => DoctorRepository(getIt()));
  getIt.registerLazySingleton(() => MedicationRepository(getIt()));
  getIt.registerLazySingleton(() => ScheduleRepository(getIt()));
  getIt.registerLazySingleton(() => ChatRepository(getIt()));
  getIt.registerLazySingleton(() => FamilyRepository(getIt()));
  getIt.registerLazySingleton(() => ReportRepository(getIt()));
  getIt.registerLazySingleton(() => NotificationRepository(getIt()));

  // BLoCs
  getIt.registerFactory(() => AuthBloc(getIt()));
  getIt.registerFactory(() => LocaleBloc());
}
