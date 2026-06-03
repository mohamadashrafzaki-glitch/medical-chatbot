import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:medime_app/core/network/api_client.dart';
import 'package:medime_app/data/models/doctor_dto.dart';
import 'package:medime_app/data/repositories/auth_repository.dart';
import 'package:medime_app/presentation/pages/booking/booking_page.dart';

// Minimal ApiClient override — never hits network.
class _FakeApiClient extends ApiClient {
  _FakeApiClient() : super(storage: const FlutterSecureStorage());

  @override
  Future<Response<dynamic>> get(String path,
          {Map<String, dynamic>? queryParams}) async =>
      Response(
        requestOptions: RequestOptions(path: path),
        data: <dynamic>[],
        statusCode: 200,
      );
}

class _FakeDoctorRepository extends DoctorRepository {
  final List<String> _specialties;
  final List<Map<String, dynamic>> _doctors;

  _FakeDoctorRepository({
    List<String> specialties = const [],
    List<Map<String, dynamic>> doctors = const [],
  })  : _specialties = specialties,
        _doctors = doctors,
        super(_FakeApiClient());

  @override
  Future<List<String>> getSpecialties() async => _specialties;

  @override
  Future<List<DoctorDto>> searchDoctors(
          {String? specialty, String? city, String? country}) async =>
      _doctors.map(DoctorDto.fromJson).toList();
}

Widget _wrap(Widget child) => MaterialApp(home: child);

final _getIt = GetIt.instance;

void main() {
  setUp(() async {
    await _getIt.reset();
  });

  tearDown(() async {
    await _getIt.reset();
  });

  group('BookingPage', () {
    testWidgets('shows loading indicator on first frame', (tester) async {
      _getIt.registerLazySingleton<DoctorRepository>(
          () => _FakeDoctorRepository());
      await tester.pumpWidget(_wrap(const BookingPage()));
      // Before async specialties load completes
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows "Schedule Doctor" in AppBar', (tester) async {
      _getIt.registerLazySingleton<DoctorRepository>(
          () => _FakeDoctorRepository());
      await tester.pumpWidget(_wrap(const BookingPage()));
      await tester.pump();
      expect(find.text('Schedule Doctor'), findsOneWidget);
    });

    testWidgets('shows "Find Doctors" button', (tester) async {
      _getIt.registerLazySingleton<DoctorRepository>(
          () => _FakeDoctorRepository());
      await tester.pumpWidget(_wrap(const BookingPage()));
      await tester.pump();
      expect(find.text('Find Doctors'), findsOneWidget);
    });

    testWidgets('shows "No doctors found" when no specialties', (tester) async {
      _getIt.registerLazySingleton<DoctorRepository>(
          () => _FakeDoctorRepository());
      await tester.pumpWidget(_wrap(const BookingPage()));
      await tester.pumpAndSettle();
      expect(find.text('No doctors found'), findsOneWidget);
    });

    testWidgets('shows doctor card when doctors returned', (tester) async {
      _getIt.registerLazySingleton<DoctorRepository>(() =>
          _FakeDoctorRepository(
            specialties: ['Cardiology'],
            doctors: [
              {
                'id': '1',
                'first_name': 'John',
                'last_name': 'Smith',
                'specialization': 'Cardiology',
                'facility_name': 'City Hospital',
                'consultation_price': '100',
                'is_available_today': true,
              }
            ],
          ));
      await tester.pumpWidget(_wrap(const BookingPage()));
      await tester.pumpAndSettle();
      expect(find.text('Dr. John Smith'), findsOneWidget);
      expect(find.text('City Hospital'), findsOneWidget);
    });

    testWidgets('shows "Available" badge when is_available_today', (tester) async {
      _getIt.registerLazySingleton<DoctorRepository>(() =>
          _FakeDoctorRepository(
            specialties: ['Cardiology'],
            doctors: [
              {
                'id': '1',
                'first_name': 'Jane',
                'last_name': 'Doe',
                'specialization': 'Cardiology',
                'facility_name': 'Central Clinic',
                'consultation_price': '80',
                'is_available_today': true,
              }
            ],
          ));
      await tester.pumpWidget(_wrap(const BookingPage()));
      await tester.pumpAndSettle();
      expect(find.text('Available'), findsOneWidget);
    });

    testWidgets('shows specialization and facility name', (tester) async {
      _getIt.registerLazySingleton<DoctorRepository>(() =>
          _FakeDoctorRepository(
            specialties: ['Neurology'],
            doctors: [
              {
                'id': '2',
                'first_name': 'Ali',
                'last_name': 'Hassan',
                'specialization': 'Neurology',
                'facility_name': 'Brain Center',
                'consultation_price': '150',
                'is_available_today': false,
              }
            ],
          ));
      await tester.pumpWidget(_wrap(const BookingPage()));
      await tester.pumpAndSettle();
      expect(find.text('Neurology'), findsAtLeastNWidgets(1));
      expect(find.text('Brain Center'), findsOneWidget);
    });

    testWidgets('shows consultation price on doctor card', (tester) async {
      _getIt.registerLazySingleton<DoctorRepository>(() =>
          _FakeDoctorRepository(
            specialties: ['Cardiology'],
            doctors: [
              {
                'id': '3',
                'first_name': 'Sara',
                'last_name': 'Lee',
                'specialization': 'Cardiology',
                'facility_name': 'Heart Clinic',
                'consultation_price': '200',
                'is_available_today': false,
              }
            ],
          ));
      await tester.pumpWidget(_wrap(const BookingPage()));
      await tester.pumpAndSettle();
      expect(find.text('\$200'), findsOneWidget);
    });

    testWidgets('shows "View Details" and "Book" buttons per doctor', (tester) async {
      _getIt.registerLazySingleton<DoctorRepository>(() =>
          _FakeDoctorRepository(
            specialties: ['Cardiology'],
            doctors: [
              {
                'id': '4',
                'first_name': 'Omar',
                'last_name': 'Yusuf',
                'specialization': 'Cardiology',
                'facility_name': 'MedCenter',
                'consultation_price': '120',
                'is_available_today': false,
              }
            ],
          ));
      await tester.pumpWidget(_wrap(const BookingPage()));
      await tester.pumpAndSettle();
      expect(find.text('View Details'), findsOneWidget);
      expect(find.text('Book'), findsOneWidget);
    });
  });
}
