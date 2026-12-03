import 'package:flutter/material.dart';
import 'l10n/app_localizations.dart';
import 'views/auth/register_screen.dart';
import 'views/auth/forgot_password_screen.dart';
import 'views/auth/login_screen.dart';
import 'views/auth/complete_profile_screen.dart';
import 'views/appointments/doctor_details_screen.dart';
import 'views/chat/ai_chat_screen.dart';

import 'views/main_screen.dart';
import 'views/calls/specialty_doctors_screen.dart';
import 'views/calls/queue_waiting_screen.dart';
import 'views/calls/video_call_screen.dart';

class AppRoutes {
  static const String login = '/login';
  static const String main = '/';
  static const String dashboard = '/dashboard';
  static const String appointments = '/appointments';
  static const String ehr = '/ehr';
  static const String healthSummary = '/health-summary';
  static const String settings = '/settings';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String completeProfile = '/complete-profile';
  static const String doctorDetails = '/doctor-details';
  static const String aiChat = '/ai-chat';
  static const String specialtyDoctors = '/specialty-doctors';
  static const String queueWaiting = '/queue-waiting';
  static const String videoCall = '/video-call';

  static Map<String, WidgetBuilder> get routes {
    return {
      login: (context) => const LoginScreen(),
      dashboard: (context) => const MainScreen(initialIndex: 0),
      appointments: (context) => const MainScreen(initialIndex: 4),
      ehr: (context) => const MainScreen(initialIndex: 1),
      healthSummary: (context) => const MainScreen(initialIndex: 3),
      settings: (context) => const MainScreen(initialIndex: 5),
      register: (context) => const RegisterScreen(),
      completeProfile: (context) => const CompleteProfileScreen(),
      forgotPassword: (context) => const ForgotPasswordScreen(),
      doctorDetails: (context) => const DoctorDetailsScreen(),
      aiChat: (context) => const AIChatScreen(),
      specialtyDoctors: (context) => const SpecialtyDoctorsScreen(),
      queueWaiting: (context) => const QueueWaitingScreen(),
      videoCall: (context) => const VideoCallScreen(),
    };
  }

  // Navigation methods
  static Future<void> navigateToDashboard(BuildContext context) {
    return Navigator.pushNamedAndRemoveUntil(
      context,
      dashboard,
      (route) => false,
    );
  }

  static Future<void> navigateToAppointments(BuildContext context) {
    return Navigator.pushNamed(context, appointments);
  }

  static Future<void> navigateToEHR(BuildContext context) {
    return Navigator.pushNamed(context, ehr);
  }

  static Future<void> navigateToHealthSummary(BuildContext context) {
    return Navigator.pushNamed(context, healthSummary);
  }

  static Future<void> navigateToSettings(BuildContext context) {
    return Navigator.pushNamed(context, settings);
  }

  static Future<void> navigateToLogin(BuildContext context) {
    return Navigator.pushNamedAndRemoveUntil(
      context,
      login,
      (route) => false,
    );
  }

  static Future<void> navigateToRegister(BuildContext context) {
    return Navigator.pushNamed(context, register);
  }

  static Future<void> navigateToCompleteProfile(BuildContext context) {
    return Navigator.pushNamedAndRemoveUntil(
      context,
      completeProfile,
      (route) => false,
    );
  }

  static Future<void> navigateToForgotPassword(BuildContext context) {
    return Navigator.pushNamed(context, forgotPassword);
  }

  static Future<void> navigateToDoctorDetails(
      BuildContext context, String doctorId) {
    return Navigator.pushNamed(
      context,
      doctorDetails,
      arguments: doctorId,
    );
  }

  static Future<void> navigateToAIChat(BuildContext context) {
    return Navigator.pushNamed(context, aiChat);
  }

  // Bottom navigation bar
  static Widget buildBottomNavigationBar(
      BuildContext context, int currentIndex) {
    final localizations = AppLocalizations.of(context);
    return BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: (index) {
        if (index == currentIndex) return;
        switch (index) {
          case 0:
            Navigator.pushNamedAndRemoveUntil(
              context,
              dashboard,
              (route) => false,
            );
            break;
          case 1:
            Navigator.pushNamedAndRemoveUntil(
              context,
              ehr,
              (route) => false,
            );
            break;
          case 2:
            Navigator.pushNamedAndRemoveUntil(
              context,
              aiChat,
              (route) => false,
            );
            break;
          case 3:
            Navigator.pushNamedAndRemoveUntil(
              context,
              healthSummary,
              (route) => false,
            );
            break;
          case 4:
            Navigator.pushNamedAndRemoveUntil(
              context,
              appointments,
              (route) => false,
            );
            break;
          case 5:
            Navigator.pushNamedAndRemoveUntil(
              context,
              settings,
              (route) => false,
            );
            break;
        }
      },
      type: BottomNavigationBarType.fixed,
      items: [
        BottomNavigationBarItem(
          icon: const Icon(Icons.dashboard_outlined),
          activeIcon: const Icon(Icons.dashboard),
          label: localizations?.nav_dashboard ?? 'Dashboard',
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.folder_shared_outlined),
          activeIcon: const Icon(Icons.folder_shared),
          label: localizations?.nav_ehr ?? 'EHR',
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.chat_outlined),
          activeIcon: const Icon(Icons.chat),
          label: localizations?.ai_chat ?? 'AI Chat',
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.analytics_outlined),
          activeIcon: const Icon(Icons.analytics),
          label: localizations?.health_records ?? 'Health Records',
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.calendar_today_outlined),
          activeIcon: const Icon(Icons.calendar_today),
          label: localizations?.nav_appointments ?? 'Appointments',
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.settings_outlined),
          activeIcon: const Icon(Icons.settings),
          label: localizations?.nav_settings ?? 'Settings',
        ),
      ],
    );
  }
}
