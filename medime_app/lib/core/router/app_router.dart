import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/di/service_locator.dart';
import '../../presentation/blocs/auth/auth_bloc.dart';
import '../../presentation/pages/auth/login_page.dart';
import '../../presentation/pages/auth/register_page.dart';
import '../../presentation/pages/auth/register/register_identity_page.dart';
import '../../presentation/pages/auth/register/register_address_page.dart';
import '../../presentation/pages/auth/register/register_clinical_page.dart';
import '../../presentation/pages/auth/register/verify_email_page.dart' as reg_verify;
import '../../presentation/pages/auth/register/register_complete_page.dart';
import '../../presentation/pages/auth/forgot_password_page.dart';
import '../../presentation/pages/auth/reset_password_page.dart';
import '../../presentation/pages/auth/email_verification_page.dart';
import '../../presentation/pages/auth/mfa_verification_page.dart';
import '../../presentation/pages/auth/login_approval_waiting_page.dart';
import '../../presentation/pages/profile/security_settings_page.dart';
import '../../presentation/pages/profile/personal_info_page.dart';
import '../../presentation/pages/profile/mfa_setup_page.dart';
import '../../presentation/pages/home/home_page.dart';
import '../../presentation/pages/schedule/schedule_page.dart';
import '../../presentation/pages/medication/medication_page.dart';
import '../../presentation/pages/appointments/appointments_page.dart';
import '../../presentation/pages/appointments/appointment_detail_page.dart';
import '../../data/models/appointment_dto.dart';
import '../../presentation/pages/family/family_page.dart';
import '../../presentation/pages/family/family_member_detail_page.dart';
import '../../presentation/pages/booking/booking_page.dart';
import '../../presentation/pages/booking/booking_result_page.dart';
import '../../presentation/pages/booking/doctor_detail_page.dart';
import '../../presentation/pages/booking/select_time_slot_page.dart';
import '../../presentation/pages/profile/insurance_page.dart';
import '../../presentation/pages/profile/emergency_contacts_page.dart';
import '../../presentation/pages/medical_history/medical_history_page.dart';
import '../../presentation/pages/reports/reports_page.dart';
import '../../presentation/pages/chatbot/chatbot_page.dart';
import '../../presentation/pages/summary/summary_page.dart';
import '../../presentation/pages/notifications/notifications_page.dart';
import '../../presentation/pages/lab/lab_results_page.dart';
import '../../presentation/pages/pharmacy/pharmacy_order_page.dart';
import '../../presentation/pages/profile/profile_page.dart';
import '../../presentation/pages/medication/medication_refill_page.dart';
import '../../presentation/pages/medication/my_orders_page.dart';
import '../../presentation/pages/medication/order_confirmation_page.dart';
import '../../presentation/pages/medication/add_medication_page.dart';
import '../../presentation/pages/settings/settings_page.dart';
import '../../presentation/pages/lifestyle/lifestyle_onboarding_page.dart';
import '../../presentation/pages/shell/app_shell.dart';

/// Adapts an Auth BLoC stream into a [Listenable] for [GoRouter.refreshListenable].
/// go_router 13.x removed the built-in GoRouterRefreshStream; this is the
/// standard replacement.
// TODO(F-086): _RefreshStream is never disposed because AppRouter uses a static
// GoRouter. To fix, make AppRouter non-static, hold the _RefreshStream instance,
// and dispose it in AppRouter.dispose().
class _RefreshStream extends ChangeNotifier {
  late final StreamSubscription<dynamic> _sub;
  _RefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _sub = stream.listen((_) => notifyListeners());
  }
  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

class AppRouter {
  static final router = GoRouter(
    initialLocation: '/login',
    refreshListenable: _RefreshStream(getIt<AuthBloc>().stream),
    redirect: (context, state) {
      final auth = getIt<AuthBloc>().state;
      final loggedIn = auth is Authenticated || auth is MfaEnabled || auth is MfaSetupReady || auth is MfaDisabled;
      final pending = auth is AuthInitial || auth is AuthLoading;
      final onAuthPage = state.matchedLocation == '/login' ||
          state.matchedLocation == '/register' ||
          state.matchedLocation == '/register/identity' ||
          state.matchedLocation == '/register/address' ||
          state.matchedLocation == '/register/clinical' ||
          state.matchedLocation == '/register/verify' ||
          state.matchedLocation == '/register/complete' ||
          state.matchedLocation == '/forgot-password' ||
          state.matchedLocation == '/verify-email' ||
          state.matchedLocation == '/mfa-verify' ||
          state.matchedLocation == '/login-approval' ||
          state.matchedLocation == '/reset-password';
      if (pending) return null;
      if (!loggedIn && !onAuthPage) {
        // Intermediate auth states have dedicated flow pages — don't punt
        // them back to /login. Their builders fall back to the AuthBloc
        // state for page arguments since redirects can't carry `extra`.
        if (auth is MfaRequired) return '/mfa-verify';
        if (auth is EmailVerificationRequired) return '/verify-email';
        if (auth is LoginApprovalRequired) return '/login-approval';
        return '/login';
      }
      if (loggedIn && onAuthPage && !state.matchedLocation.startsWith('/register/')) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterPage()),
      GoRoute(
        path: '/register/identity',
        builder: (_, state) => RegisterIdentityPage(
            registrationData: (state.extra as Map<String, dynamic>?) ?? {}),
      ),
      GoRoute(
        path: '/register/address',
        builder: (_, state) => RegisterAddressPage(
            registrationData: (state.extra as Map<String, dynamic>?) ?? {}),
      ),
      GoRoute(
        path: '/register/clinical',
        builder: (_, state) => RegisterClinicalPage(
            registrationData: (state.extra as Map<String, dynamic>?) ?? {}),
      ),
      GoRoute(
        path: '/register/verify',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return reg_verify.VerifyEmailPage(
            email: (extra['email'] as String?) ?? '',
            registrationData: extra,
          );
        },
      ),
      GoRoute(
        path: '/register/complete',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return RegisterCompletePage(
            firstName: (extra['firstName'] as String?) ?? 'there',
          );
        },
      ),
      GoRoute(path: '/forgot-password', builder: (_, __) => const ForgotPasswordPage()),
      GoRoute(
        path: '/reset-password',
        builder: (_, state) => ResetPasswordPage(token: state.uri.queryParameters['token'] ?? ''),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (_, state) {
          final auth = getIt<AuthBloc>().state;
          return EmailVerificationPage(
            email: (state.extra as String?) ??
                (auth is EmailVerificationRequired ? auth.email : ''),
          );
        },
      ),
      GoRoute(
        path: '/mfa-verify',
        builder: (_, state) {
          final extra = (state.extra as Map<String, dynamic>?) ?? {};
          final auth = getIt<AuthBloc>().state;
          final fromState = auth is MfaRequired ? auth : null;
          return MfaVerificationPage(
            mfaToken:
                (extra['mfaToken'] as String?) ?? fromState?.mfaToken ?? '',
            mfaPreference: (extra['mfaPreference'] as String?) ??
                fromState?.mfaPreference ??
                '',
          );
        },
      ),
      GoRoute(
        path: '/login-approval',
        builder: (_, state) {
          final auth = getIt<AuthBloc>().state;
          return LoginApprovalWaitingPage(
            approvalId: (state.extra as String?) ??
                (auth is LoginApprovalRequired ? auth.approvalId : ''),
          );
        },
      ),
      ShellRoute(
        builder: (_, state, child) => AppShell(child: child),
        routes: [
          GoRoute(path: '/', builder: (_, __) => const HomePage()),
          GoRoute(path: '/schedule', builder: (_, __) => const SchedulePage()),
          GoRoute(path: '/medications', builder: (_, __) => const MedicationsPage()),
          GoRoute(path: '/lifestyle-onboarding', builder: (_, __) => const LifestyleOnboardingPage()),
          GoRoute(path: '/appointments', builder: (_, __) => const AppointmentsPage()),
          GoRoute(
            path: '/appointment/:id',
            builder: (_, state) => AppointmentDetailPage(
              apt: state.extra as AppointmentDto,
            ),
          ),
          GoRoute(path: '/family', builder: (_, __) => const FamilyCarePage()),
          GoRoute(
            path: '/family-member',
            builder: (_, state) {
              final extra = (state.extra as Map<String, dynamic>?) ?? {};
              return FamilyMemberDetailPage(
                isSelf: (extra['isSelf'] as bool?) ?? false,
                data: (extra['data'] as Map<String, dynamic>?) ?? {},
              );
            },
          ),
          GoRoute(
            path: '/booking',
            builder: (_, state) {
              final extra = state.extra;
              String? specialty;
              if (extra is Map) {
                specialty = extra['specialty'] as String?;
              } else if (extra is String) {
                specialty = extra;
              }
              return BookingPage(initialSpecialty: specialty);
            },
          ),
          GoRoute(
            path: '/doctor/:id',
            builder: (_, state) => DoctorDetailPage(doctorId: state.pathParameters['id']!),
          ),
          GoRoute(path: '/reports', builder: (_, __) => const ReportsPage()),
          GoRoute(
            path: '/report/:id',
            builder: (_, state) => ReportDetailPage(reportId: state.pathParameters['id']!),
          ),
          GoRoute(path: '/chatbot', builder: (_, __) => const ChatbotPage()),
          GoRoute(path: '/summary', builder: (_, __) => const SummaryPage()),
          GoRoute(path: '/notifications', builder: (_, __) => const NotificationsPage()),
          GoRoute(path: '/profile', builder: (_, __) => const ProfilePage()),
          GoRoute(path: '/lab-results', builder: (_, __) => const LabResultsPage()),
          GoRoute(path: '/pharmacy-order', builder: (_, __) => const PharmacyOrderPage()),
          GoRoute(path: '/my-orders', builder: (_, __) => const MyOrdersPage()),
          GoRoute(
            path: '/order-confirmation',
            builder: (_, state) {
              final extra = (state.extra as Map<String, dynamic>?) ?? {};
              final rawItems = (extra['items'] as List?) ?? const [];
              return OrderConfirmationPage(
                orderNumber: (extra['orderNumber'] as String?) ?? '',
                pharmacyName: (extra['pharmacyName'] as String?) ?? '',
                total: (extra['total'] as num?)?.toDouble() ?? 0,
                items: rawItems
                    .whereType<Map>()
                    .map((e) => Map<String, dynamic>.from(e))
                    .toList(),
                orderId: extra['orderId'] as String?,
              );
            },
          ),
          GoRoute(path: '/security-settings', builder: (_, __) => const SecuritySettingsPage()),
          GoRoute(path: '/personal-info', builder: (_, __) => const PersonalInfoPage()),
          GoRoute(path: '/mfa-setup', builder: (_, __) => const MfaSetupPage()),
          GoRoute(path: '/settings', builder: (_, __) => const SettingsPage()),
          GoRoute(path: '/medical-history', builder: (_, __) => const MedicalHistoryPage()),
          GoRoute(path: '/profile/insurance', builder: (_, __) => const InsurancePage()),
          GoRoute(path: '/profile/emergency-contacts', builder: (_, __) => const EmergencyContactsPage()),
          GoRoute(
            path: '/book/slot',
            builder: (_, state) {
              final extra = (state.extra as Map<String, dynamic>?) ?? {};
              return SelectTimeSlotPage(
                doctorId: (extra['doctorId'] as String?) ?? '',
                doctorName: (extra['doctorName'] as String?) ?? '',
                specialty: (extra['specialty'] as String?) ?? '',
              );
            },
          ),
          GoRoute(
            path: '/reschedule/:id',
            builder: (_, state) {
              final extra = (state.extra as Map<String, dynamic>?) ?? {};
              return SelectTimeSlotPage(
                doctorId: (extra['doctorId'] as String?) ?? '',
                doctorName: (extra['doctorName'] as String?) ?? '',
                specialty: (extra['specialty'] as String?) ?? '',
                rescheduleAppointmentId: state.pathParameters['id'],
              );
            },
          ),
          GoRoute(
            path: '/add-medication',
            builder: (_, state) {
              final extra = (state.extra as Map<String, dynamic>?) ?? {};
              return AddMedicationPage(
                patientId:   extra['patientId']   as String?,
                patientName: extra['patientName'] as String?,
              );
            },
          ),
          GoRoute(
            path: '/medication-refill/:id',
            builder: (_, state) {
              final extra = (state.extra as Map<String, dynamic>?) ?? {};
              // Multi-med flow: extra['meds'] is a List<RefillMed>.
              final medsExtra = extra['meds'];
              final meds = medsExtra is List<RefillMed>
                  ? medsExtra
                  : <RefillMed>[
                      // Single-med (low-stock banner) back-compat: id in path,
                      // details flat in extra.
                      RefillMed(
                        id: state.pathParameters['id']!,
                        name: (extra['medicationName'] as String?) ?? '',
                        dosage: (extra['dosage'] as String?) ?? '',
                        daysRemaining: (extra['daysRemaining'] as int?) ?? 0,
                      ),
                    ];
              return MedicationRefillPage(meds: meds);
            },
          ),
          GoRoute(
            path: '/booking-result',
            builder: (_, state) {
              final extra = (state.extra as Map<String, dynamic>?) ?? {};
              return BookingResultPage(
                result: (extra['result'] as BookingResultType?) ??
                    BookingResultType.error,
                confirmationId: extra['confirmationId'] as String?,
                doctorName: extra['doctorName'] as String?,
                date: extra['date'] as String?,
                time: extra['time'] as String?,
                errorMessage: extra['errorMessage'] as String?,
              );
            },
          ),
        ],
      ),
    ],
  );
}
