import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../presentation/pages/auth/login_page.dart';
import '../../presentation/pages/auth/register_page.dart';
import '../../presentation/pages/home/home_page.dart';
import '../../presentation/pages/schedule/schedule_page.dart';
import '../../presentation/pages/medication/medication_page.dart';
import '../../presentation/pages/family/family_page.dart';
import '../../presentation/pages/booking/booking_page.dart';
import '../../presentation/pages/booking/doctor_detail_page.dart';
import '../../presentation/pages/reports/reports_page.dart';
import '../../presentation/pages/reports/report_detail_page.dart';
import '../../presentation/pages/chatbot/chatbot_page.dart';
import '../../presentation/pages/summary/summary_page.dart';
import '../../presentation/pages/notifications/notifications_page.dart';
import '../../presentation/pages/lab/lab_results_page.dart';
import '../../presentation/pages/pharmacy/pharmacy_order_page.dart';
import '../../presentation/pages/profile/profile_page.dart';
import '../../presentation/pages/shell/app_shell.dart';

class AppRouter {
  static final router = GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterPage()),
      ShellRoute(
        builder: (_, state, child) => AppShell(child: child),
        routes: [
          GoRoute(path: '/', builder: (_, __) => const HomePage()),
          GoRoute(path: '/schedule', builder: (_, __) => const SchedulePage()),
          GoRoute(path: '/medications', builder: (_, __) => const MedicationPage()),
          GoRoute(path: '/family', builder: (_, __) => const FamilyPage()),
          GoRoute(path: '/booking', builder: (_, __) => const BookingPage()),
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
        ],
      ),
    ],
  );
}
