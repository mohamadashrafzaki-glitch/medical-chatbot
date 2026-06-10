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
  final List<Map<String, dynamic>> labs;
  final DioException? putError;

  int groupedCalls = 0;
  String? lastPutPath;
  dynamic lastPutData;

  _FakeApiClient({
    Map<String, dynamic>? grouped,
    bool shouldThrow = false,
    this.labs = const [],
    this.putError,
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
    if (path == '/lab/directory') {
      return Response(
        requestOptions: RequestOptions(path: path),
        data: labs,
        statusCode: 200,
      );
    }
    groupedCalls++;
    return Response(
      requestOptions: RequestOptions(path: path),
      data: _grouped,
      statusCode: 200,
    );
  }

  @override
  Future<Response<dynamic>> put(String path, {dynamic data}) async {
    lastPutPath = path;
    lastPutData = data;
    if (putError != null) throw putError!;
    return Response(
      requestOptions: RequestOptions(path: path),
      data: {
        'message': 'Referral destination updated',
        'labId': (data as Map)['labId'],
        'labName': 'Metro Diagnostics',
      },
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

  Map<String, dynamic> referralGrouped() => {
        'prescriptions': [],
        'labResults': [],
        'pendingReferrals': [
          {
            'id': 'ref-1',
            'reason': 'Blood work needed',
            'type': 'lab',
            'urgency': 'routine',
            'status': 'pending',
            'lab_name': 'City Lab',
            'lab_city': 'Cairo',
            'to_lab_id': 'lab-1',
            'tests': ['CBC', 'HbA1c'],
            'doctor_name': 'Dr. Test',
            'date': '12 Jun 2026',
          }
        ],
      };

  final labDirectory = [
    {'id': 'lab-1', 'name': 'City Lab', 'city': 'Cairo', 'address': '1 Nile St', 'phone': '0100'},
    {'id': 'lab-2', 'name': 'Metro Diagnostics', 'city': 'Giza', 'address': '9 Ring Rd', 'phone': '0101'},
  ];

  Future<void> openReferralSheet(WidgetTester tester) async {
    await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pending Referrals'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Blood work needed'));
    await tester.pumpAndSettle();
  }

  group('detail sheets', () {
    testWidgets('tapping a prescription card opens its detail sheet with items',
        (tester) async {
      _register(_FakeApiClient(grouped: {
        'prescriptions': [
          {
            'diagnosis': 'Hypertension',
            'symptoms': 'High BP',
            'doctor_name': 'Dr. Adam Smith',
            'date': '12 Jun 2026',
            'items': [
              {
                'name': 'Amlodipine',
                'dosage': '5mg',
                'frequency': 'Once daily',
                'duration': '30 days',
                'instructions': 'Take with food',
              }
            ],
          }
        ],
        'labResults': [],
        'pendingReferrals': [],
      }));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hypertension'));
      await tester.pumpAndSettle();

      expect(find.text('Prescription Details'), findsOneWidget);
      expect(find.text('Amlodipine'), findsOneWidget);
      expect(find.text('5mg • Once daily • 30 days'), findsOneWidget);
      expect(find.text('Take with food'), findsOneWidget);
    });

    testWidgets('prescription sheet is graceful when items are missing',
        (tester) async {
      _register(_FakeApiClient(grouped: {
        'prescriptions': [
          {'diagnosis': 'Flu', 'doctor_name': 'Dr. T', 'date': '1 Jun 2026'}
        ],
        'labResults': [],
        'pendingReferrals': [],
      }));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Flu'));
      await tester.pumpAndSettle();

      expect(find.text('No items listed'), findsOneWidget);
    });

    testWidgets('tapping a lab result card opens its detail sheet',
        (tester) async {
      _register(_FakeApiClient(grouped: {
        'prescriptions': [],
        'labResults': [
          {
            'title': 'CBC Panel',
            'notes': 'Normal range',
            'doctor_name': 'Dr. Jane Doe',
            'date': '15 Jun 2026',
            'document_url': 'https://files.medime.dev/results/abc.pdf',
          }
        ],
        'pendingReferrals': [],
      }));
      await tester.pumpWidget(_wrap(const MedicalHistoryPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lab Results'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CBC Panel').first);
      await tester.pumpAndSettle();

      expect(find.text('Lab Result Details'), findsOneWidget);
      expect(find.text('Open Document'), findsOneWidget);
    });

    testWidgets('tapping a referral card opens the referral detail sheet',
        (tester) async {
      _register(_FakeApiClient(grouped: referralGrouped(), labs: labDirectory));
      await openReferralSheet(tester);

      expect(find.text('Referral Details'), findsOneWidget);
      expect(find.text('LAB'), findsOneWidget); // type badge
      expect(find.text('ROUTINE'), findsOneWidget); // urgency badge
      expect(find.text('CBC'), findsOneWidget); // tests chips
      expect(find.text('HbA1c'), findsOneWidget);
      expect(find.text('City Lab — Cairo'), findsOneWidget); // current lab
      expect(find.text('Change Lab'), findsOneWidget);
    });

    testWidgets(
        'picking a lab calls PUT with right args, reloads, and shows snackbar',
        (tester) async {
      final api = _FakeApiClient(grouped: referralGrouped(), labs: labDirectory);
      _register(api);
      await openReferralSheet(tester);

      await tester.tap(find.text('Change Lab'));
      await tester.pumpAndSettle();

      // Picker open: current lab highlighted, other selectable.
      expect(find.text('Select Lab'), findsOneWidget);
      expect(find.text('Metro Diagnostics'), findsOneWidget);

      await tester.tap(find.text('Metro Diagnostics'));
      await tester.pumpAndSettle();
      expect(find.text('Send this referral to Metro Diagnostics?'), findsOneWidget);

      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();

      expect(api.lastPutPath, '/medical-history/referrals/ref-1/destination');
      expect(api.lastPutData, {'labId': 'lab-2'});
      expect(api.groupedCalls, 2); // initial load + reload after change
      expect(find.text('Lab changed to Metro Diagnostics'), findsOneWidget);
    });

    testWidgets('tapping the current lab does NOT call PUT', (tester) async {
      final api = _FakeApiClient(grouped: referralGrouped(), labs: labDirectory);
      _register(api);
      await openReferralSheet(tester);

      await tester.tap(find.text('Change Lab'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('City Lab').last);
      await tester.pumpAndSettle();

      expect(find.text('Send this referral to City Lab?'), findsNothing);
      expect(api.lastPutPath, isNull);
    });

    testWidgets('409 from backend surfaces its message in a snackbar',
        (tester) async {
      final api = _FakeApiClient(
        grouped: referralGrouped(),
        labs: labDirectory,
        putError: DioException(
          requestOptions: RequestOptions(path: ''),
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: RequestOptions(path: ''),
            statusCode: 409,
            data: {'error': 'Referral can no longer be modified'},
          ),
        ),
      );
      _register(api);
      await openReferralSheet(tester);

      await tester.tap(find.text('Change Lab'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Metro Diagnostics'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();

      expect(find.text('Referral can no longer be modified'), findsOneWidget);
      expect(api.groupedCalls, 1); // no reload on failure
    });
  });

  group('UserRepository new endpoints', () {
    test('getLabDirectory parses the flat lab list', () async {
      final api = _FakeApiClient(labs: labDirectory);
      final repo = UserRepository(api);
      final labs = await repo.getLabDirectory();
      expect(labs, hasLength(2));
      expect(labs.first['name'], 'City Lab');
    });

    test('changeReferralDestination PUTs labId to the referral endpoint',
        () async {
      final api = _FakeApiClient();
      final repo = UserRepository(api);
      final res = await repo.changeReferralDestination(
          referralId: 'ref-9', labId: 'lab-2');
      expect(api.lastPutPath, '/medical-history/referrals/ref-9/destination');
      expect(api.lastPutData, {'labId': 'lab-2'});
      expect(res['labName'], 'Metro Diagnostics');
    });
  });
}
