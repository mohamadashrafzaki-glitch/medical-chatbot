import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:medime_app/core/network/api_client.dart';
import 'package:medime_app/data/repositories/auth_repository.dart';
import 'package:medime_app/presentation/pages/medical_history/medical_history_page.dart';

class _FakeApiClient extends ApiClient {
  final Map<String, dynamic> _grouped;
  final bool _shouldThrow;

  _FakeApiClient({
    Map<String, dynamic>? grouped,
    bool shouldThrow = false,
  })  : _grouped = grouped ??
            const {
              'prescriptions': [],
              'labResults': [],
              'pendingReferrals': [],
            },
        _shouldThrow = shouldThrow;

  @override
  Future<Response<dynamic>> get(String path,
      {Map<String, dynamic>? queryParams}) async {
    if (_shouldThrow) throw Exception('Network error');
    return Response(
      requestOptions: RequestOptions(path: path),
      data: _grouped,
      statusCode: 200,
    );
  }
}

Widget _wrap(Widget child) => MaterialApp(home: child);

final _getIt = GetIt.instance;

void _register(ApiClient client) {
  _getIt.registerLazySingleton<ApiClient>(() => client);
  _getIt.registerLazySingleton<UserRepository>(
      () => UserRepository(_getIt<ApiClient>()));
}

void main() {
  setUp(() async {
    await _getIt.reset();
  });

  tearDown(() async {
    await _getIt.reset();
  });

  group('MedicalHistoryPage', () {
    testWidgets('shows loading spinner before data loads', (tester) async {
      _register(_FakeApiClient());
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows "Medical History" header', (tester) async {
      _register(_FakeApiClient());
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pump();
      expect(find.text('Medical History'), findsOneWidget);
    });

    testWidgets('renders the three category menu chips', (tester) async {
      _register(_FakeApiClient());
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('Prescriptions'), findsOneWidget);
      expect(find.text('Lab Results'), findsOneWidget);
      expect(find.text('Pending Referrals'), findsOneWidget);
    });

    testWidgets('shows empty state for default prescriptions tab',
        (tester) async {
      _register(_FakeApiClient());
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('No prescriptions yet'), findsOneWidget);
    });

    testWidgets('shows error view on API failure', (tester) async {
      _register(_FakeApiClient(shouldThrow: true));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('renders a prescription card', (tester) async {
      _register(_FakeApiClient(grouped: {
        'prescriptions': [
          {
            'diagnosis': 'Hypertension',
            'symptoms': 'High BP',
            'doctor_name': 'Dr. Adam Smith',
            'date': '12 Jun 2026',
          }
        ],
        'labResults': [],
        'pendingReferrals': [],
      }));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('Hypertension'), findsOneWidget);
      expect(find.text('Dr. Adam Smith'), findsOneWidget);
      expect(find.text('12 Jun 2026'), findsOneWidget);
    });

    testWidgets('switching to Lab Results tab shows lab result', (tester) async {
      _register(_FakeApiClient(grouped: {
        'prescriptions': [],
        'labResults': [
          {
            'title': 'CBC Panel',
            'notes': 'Normal range',
            'doctor_name': 'Dr. Jane Doe',
            'date': '15 Jun 2026',
          }
        ],
        'pendingReferrals': [],
      }));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lab Results'));
      await tester.pumpAndSettle();
      expect(find.text('CBC Panel'), findsOneWidget);
      expect(find.text('Dr. Jane Doe'), findsOneWidget);
    });

    testWidgets('switching to Pending Referrals tab shows referral',
        (tester) async {
      _register(_FakeApiClient(grouped: {
        'prescriptions': [],
        'labResults': [],
        'pendingReferrals': [
          {
            'reason': 'Blood work needed',
            'lab_name': 'City Lab',
            'doctor_name': 'Dr. Test',
            'date': '12 Jun 2026',
          }
        ],
      }));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Pending Referrals'));
      await tester.tap(find.text('Pending Referrals'));
      await tester.pumpAndSettle();
      expect(find.text('Blood work needed'), findsOneWidget);
      expect(find.text('City Lab'), findsOneWidget);
    });
  });
}
