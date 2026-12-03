import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart' as app_auth;
import 'providers/language_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/health_provider.dart';
import 'providers/ble_device_provider.dart';
import 'providers/appointment_provider.dart';
import 'providers/ai_provider.dart';
import 'providers/call_provider.dart';
import 'providers/profile_provider.dart';
import 'core/services/background_service.dart';
import 'core/services/auth_service.dart';
import 'views/auth/login_screen.dart';
import 'views/auth/complete_profile_screen.dart';
import 'views/main_screen.dart';
import 'l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'routes.dart';
import 'core/utils/app_navigator.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables
  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint('Error loading .env file: $e');
  }

  // Initialize Background Service
  try {
    await BackgroundService().initialize();
    debugPrint('Background Service initialized');
  } catch (e) {
    debugPrint('Background Service initialization failed: $e');
  }

  // Check Auth State
  final prefs = await SharedPreferences.getInstance();
  final rememberMe = prefs.getBool('remember_me') ?? false;
  final biometricEnabled = prefs.getBool('biometric_enabled') ?? false;
  final authService = AuthService();

  if (!rememberMe) {
    await authService.logout();
  }

  final authed = await authService.isAuthenticated();
  Widget initialScreen;

  if (authed) {
    if (biometricEnabled) {
      initialScreen = const LoginScreen(autoBiometric: true);
    } else {
      final userProfile = await authService.getUserProfile();
      if (userProfile?['date_of_birth'] == null) {
        initialScreen = const CompleteProfileScreen();
      } else {
        initialScreen = const MainScreen();
      }
    }
  } else {
    initialScreen = const LoginScreen();
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => app_auth.AuthProvider()),
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => HealthProvider()),
        ChangeNotifierProvider(create: (_) => BleDeviceProvider.create()),
        ChangeNotifierProvider(create: (_) => AppointmentProvider()),
        ChangeNotifierProvider(create: (_) => AiProvider()),
        ChangeNotifierProvider(create: (_) => CallProvider()),
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
      ],
      child: MyApp(home: initialScreen),
    ),
  );
}

class MyApp extends StatelessWidget {
  final Widget home;
  
  const MyApp({super.key, required this.home});

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      onGenerateTitle: (context) {
        return AppLocalizations.of(context)?.app_name ?? 'El-Mostawsaf';
      },
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: const Color(0xFF0D47A1),
        useMaterial3: true,
        brightness: Brightness.light,
        fontFamily: 'Roboto',
        snackBarTheme: SnackBarThemeData(
          backgroundColor: const Color(0xFF1E1E1E), // Dark floating pill
          contentTextStyle: const TextStyle(color: Colors.white, fontSize: 16),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 6,
          insetPadding:
              const EdgeInsets.only(bottom: 90, left: 16, right: 16, top: 24),
        ),
      ),
      darkTheme: ThemeData(
        primaryColor: const Color(0xFF42A5F5),
        useMaterial3: true,
        brightness: Brightness.dark,
        fontFamily: 'Roboto',
        snackBarTheme: SnackBarThemeData(
          backgroundColor: const Color(0xFF333333), // Floating pill
          contentTextStyle: const TextStyle(color: Colors.white, fontSize: 16),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 6,
          insetPadding:
              const EdgeInsets.only(bottom: 90, left: 16, right: 16, top: 24),
        ),
      ),
      themeMode: themeProvider.themeMode,
      locale: languageProvider.locale,
      supportedLocales: const [
        Locale('en'),
        Locale('ar'),
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      navigatorKey: AppNavigator.navigatorKey,
      routes: AppRoutes.routes,
      home: home,
    );
  }
}


