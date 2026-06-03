import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:medime_app/core/network/api_client.dart';
import 'package:medime_app/presentation/pages/medical_history/medical_history_page.dart';

class _FakeApiClient extends ApiClient {
  final List<Map<String, dynamic>> _data;
  final bool _shouldThrow;

  _FakeApiClient({
    List<Map<String, dynamic>> data = const [],
    bool shouldThrow = false,
  })  : _data = data,
        _shouldThrow = shouldThrow,
        super(storage: const FlutterSecureStorage());

  @override
  Future<Response<dynamic>> get(String path,
      {Map<String, dynamic>? queryParams}) async {
    if (_shouldThrow) throw Exception('Network error');
    return Response(
      requestOptions: RequestOptions(path: path),
      data: _data,
      statusCode: 200,
    );
  }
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

  group('MedicalHistoryPage', () {
    testWidgets('shows loading spinner before data loads', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient());
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      // First frame — async _load() not yet complete
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows "Medical History" in AppBar', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient());
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pump();
      expect(find.text('Medical History'), findsOneWidget);
    });

    testWidgets('shows empty state when no events', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient());
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('No medical history yet'), findsOneWidget);
    });

    testWidgets('shows empty state supporting text', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient());
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(
        find.text('Your visits, referrals and results will appear here.'),
        findsOneWidget,
      );
    });

    testWidgets('shows empty state on API error', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(
          () => _FakeApiClient(shouldThrow: true));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('No medical history yet'), findsOneWidget);
    });

    testWidgets('shows appointment event card', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient(data: [
            {
              'event_type': 'appointment',
              'event_date': '2026-06-10',
              'doctor_name': 'Dr. Adam Smith',
              'diagnosis': 'Routine checkup',
            }
          ]));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('Dr. Adam Smith'), findsOneWidget);
      expect(find.text('Routine checkup'), findsOneWidget);
    });

    testWidgets('shows event_date on card', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient(data: [
            {
              'event_type': 'appointment',
              'event_date': '2026-06-10',
              'doctor_name': 'Dr. Test',
            }
          ]));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('2026-06-10'), findsOneWidget);
    });

    testWidgets('"Appointment" label for appointment event', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient(data: [
            {
              'event_type': 'appointment',
              'event_date': '2026-06-10',
              'doctor_name': 'Dr. Test',
            }
          ]));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('Appointment'), findsOneWidget);
    });

    testWidgets('"Lab Result" label for lab_result event', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient(data: [
            {
              'event_type': 'lab_result',
              'event_date': '2026-06-15',
              'doctor_name': 'Dr. Jane Doe',
            }
          ]));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('Lab Result'), findsOneWidget);
    });

    testWidgets('"Referral" label for referral event', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient(data: [
            {
              'event_type': 'referral',
              'event_date': '2026-06-12',
              'doctor_name': 'Dr. Test',
            }
          ]));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('Referral'), findsOneWidget);
    });

    testWidgets('"Prescription" label for prescription event', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient(data: [
            {
              'event_type': 'prescription',
              'event_date': '2026-06-12',
              'notes': 'Take 10mg daily',
            }
          ]));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('Prescription'), findsOneWidget);
    });

    testWidgets('"Follow-up" label for followup event', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient(data: [
            {
              'event_type': 'followup',
              'event_date': '2026-07-01',
              'doctor_name': 'Dr. Test',
            }
          ]));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('Follow-up'), findsOneWidget);
    });

    testWidgets('shows notes when present', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient(data: [
            {
              'event_type': 'prescription',
              'event_date': '2026-06-12',
              'notes': 'Take 10mg daily',
            }
          ]));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('Take 10mg daily'), findsOneWidget);
    });

    testWidgets('shows "View Document" link when document_url present',
        (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient(data: [
            {
              'event_type': 'lab_result',
              'event_date': '2026-06-15',
              'doctor_name': 'Dr. Jane Doe',
              'document_url': 'https://example.com/result.pdf',
            }
          ]));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('View Document'), findsOneWidget);
    });

    testWidgets('does not show "View Document" when document_url absent',
        (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient(data: [
            {
              'event_type': 'appointment',
              'event_date': '2026-06-10',
              'doctor_name': 'Dr. Test',
            }
          ]));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('View Document'), findsNothing);
    });

    testWidgets('renders multiple events', (tester) async {
      _getIt.registerLazySingleton<ApiClient>(() => _FakeApiClient(data: [
            {
              'event_type': 'appointment',
              'event_date': '2026-06-10',
              'doctor_name': 'Dr. Alpha',
            },
            {
              'event_type': 'lab_result',
              'event_date': '2026-06-15',
              'doctor_name': 'Dr. Beta',
            },
          ]));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('Dr. Alpha'), findsOneWidget);
      expect(find.text('Dr. Beta'), findsOneWidget);
    });
  });
}
