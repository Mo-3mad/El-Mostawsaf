import 'dart:ui';
import 'package:flutter/material.dart';
import 'dashboard/dashboard_screen.dart';
import 'appointments/appointments_screen.dart';
import 'ehr/vitals_screen.dart';
import 'ehr/health_records_screen.dart';
import 'chat/ai_chat_screen.dart';
import 'settings/settings_screen.dart';
import '../l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';

class MainScreen extends StatefulWidget {
  final int initialIndex;
  const MainScreen({super.key, this.initialIndex = 0});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Pre-load medical history so that when the user switches to the Health Records tab,
    // the data is already available instantly without any UI flicker.
    final auth = Provider.of<AuthProvider>(context, listen: false);
    if (auth.userId.isNotEmpty) {
      Provider.of<ProfileProvider>(context, listen: false).loadMedicalHistory(auth.userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final keyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0;

    final args = ModalRoute.of(context)?.settings.arguments;
    final showBle = args == 'show_ble';

    final screens = [
      const DashboardScreen(),
      const VitalsScreen(),
      AIChatScreen(isActive: _currentIndex == 2),
      HealthRecordsScreen(isActive: _currentIndex == 3),
      AppointmentsScreen(isActive: _currentIndex == 4),
      SettingsScreen(autoOpenBle: showBle),
    ];
    
    return Scaffold(
      extendBody: true,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          // Pre-warmed screens in a stack
          ...List.generate(screens.length, (index) {
            return IgnorePointer(
              ignoring: _currentIndex != index,
              child: AnimatedOpacity(
                opacity: _currentIndex == index ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeInOut,
                child: screens[index],
              ),
            );
          }),
          
          // Floating Navigation Bar (slides down off-screen when keyboard is visible)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 250),
            curve: Curves.fastOutSlowIn,
            left: 0,
            right: 0,
            bottom: keyboardVisible ? -100 : 0,
            child: _buildModernNavBar(context, localizations, isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildModernNavBar(BuildContext context, AppLocalizations? l10n, bool isDark) {
    return Container(
      height: 80,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E).withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Row(
            children: [
              Expanded(child: _buildNavItem(0, Icons.dashboard_rounded, l10n?.nav_dashboard ?? 'Dashboard')),
              Expanded(child: _buildNavItem(1, Icons.folder_shared_rounded, l10n?.nav_ehr ?? 'EHR')),
              Expanded(child: _buildNavItem(2, Icons.chat_rounded, l10n?.ai_chat ?? 'AI Chat')),
              Expanded(child: _buildNavItem(3, Icons.analytics_rounded, l10n?.health_records ?? 'Health Records')),
              Expanded(child: _buildNavItem(4, Icons.calendar_month_rounded, l10n?.nav_appointments ?? 'Appointments')),
              Expanded(child: _buildNavItem(5, Icons.settings_rounded, l10n?.nav_settings ?? 'Settings')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _currentIndex == index;
    final primaryColor = Theme.of(context).primaryColor;
    
    return GestureDetector(
      onTap: () {
        if (_currentIndex == index) return;
        setState(() {
          _currentIndex = index;
        });
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: double.infinity,
        alignment: Alignment.center,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isSelected ? primaryColor.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(
            icon,
            color: isSelected ? primaryColor : Colors.grey.shade500,
            size: isSelected ? 26 : 22,
          ),
        ),
      ),
    );
  }
}
