import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en')
  ];

  /// No description provided for @app_name.
  ///
  /// In en, this message translates to:
  /// **'El-Mostawsaf'**
  String get app_name;

  /// No description provided for @app_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Your Health Companion'**
  String get app_subtitle;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @full_name.
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get full_name;

  /// No description provided for @confirm_password.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirm_password;

  /// No description provided for @current_password.
  ///
  /// In en, this message translates to:
  /// **'Current Password'**
  String get current_password;

  /// No description provided for @new_password.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get new_password;

  /// No description provided for @submit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get submit;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @success.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get success;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @or.
  ///
  /// In en, this message translates to:
  /// **'OR'**
  String get or;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @preferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get preferences;

  /// No description provided for @dark_mode.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get dark_mode;

  /// No description provided for @dark_mode_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Switch between light and dark themes'**
  String get dark_mode_subtitle;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @notifications_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Receive health reminders and updates'**
  String get notifications_subtitle;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @arabic.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get arabic;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get security;

  /// No description provided for @biometric_login.
  ///
  /// In en, this message translates to:
  /// **'Biometric Login'**
  String get biometric_login;

  /// No description provided for @biometric_enabled_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Enabled - Use fingerprint to login'**
  String get biometric_enabled_subtitle;

  /// No description provided for @biometric_disabled_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Enable quick login with biometrics'**
  String get biometric_disabled_subtitle;

  /// No description provided for @biometric_enabled_success.
  ///
  /// In en, this message translates to:
  /// **'Biometric login enabled successfully! You can now use it on the login screen.'**
  String get biometric_enabled_success;

  /// No description provided for @biometric_error.
  ///
  /// In en, this message translates to:
  /// **'Failed to enable biometric authentication. Make sure your device supports biometrics.'**
  String get biometric_error;

  /// No description provided for @biometric_disabled.
  ///
  /// In en, this message translates to:
  /// **'Biometric login disabled'**
  String get biometric_disabled;

  /// No description provided for @change_password.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get change_password;

  /// No description provided for @change_password_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Update your account password'**
  String get change_password_subtitle;

  /// No description provided for @health_device.
  ///
  /// In en, this message translates to:
  /// **'Health Device'**
  String get health_device;

  /// No description provided for @bluetooth_device.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth Device'**
  String get bluetooth_device;

  /// No description provided for @device_connected_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Connected to health device'**
  String get device_connected_subtitle;

  /// No description provided for @no_device_connected.
  ///
  /// In en, this message translates to:
  /// **'No device connected'**
  String get no_device_connected;

  /// No description provided for @sync_data.
  ///
  /// In en, this message translates to:
  /// **'Sync Data'**
  String get sync_data;

  /// No description provided for @sync_data_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Sync health data from connected device'**
  String get sync_data_subtitle;

  /// No description provided for @data_synced.
  ///
  /// In en, this message translates to:
  /// **'Health data synced'**
  String get data_synced;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @app_version.
  ///
  /// In en, this message translates to:
  /// **'App Version'**
  String get app_version;

  /// No description provided for @privacy_policy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacy_policy;

  /// No description provided for @privacy_policy_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Read our privacy policy'**
  String get privacy_policy_subtitle;

  /// No description provided for @help_support.
  ///
  /// In en, this message translates to:
  /// **'Help & Support'**
  String get help_support;

  /// No description provided for @help_support_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Get help and contact support'**
  String get help_support_subtitle;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @logout_confirmation.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to logout?'**
  String get logout_confirmation;

  /// No description provided for @profile_updated.
  ///
  /// In en, this message translates to:
  /// **'Profile updated successfully'**
  String get profile_updated;

  /// No description provided for @please_enter_name.
  ///
  /// In en, this message translates to:
  /// **'Name must be at least 2 characters'**
  String get please_enter_name;

  /// No description provided for @connected_to_device.
  ///
  /// In en, this message translates to:
  /// **'Connected to'**
  String get connected_to_device;

  /// No description provided for @connection_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to connect to'**
  String get connection_failed;

  /// No description provided for @device_disconnected.
  ///
  /// In en, this message translates to:
  /// **'Device disconnected'**
  String get device_disconnected;

  /// No description provided for @no_devices_found.
  ///
  /// In en, this message translates to:
  /// **'No devices found'**
  String get no_devices_found;

  /// No description provided for @password_changed.
  ///
  /// In en, this message translates to:
  /// **'Password changed successfully'**
  String get password_changed;

  /// No description provided for @please_enter_current_password.
  ///
  /// In en, this message translates to:
  /// **'Please enter your current password'**
  String get please_enter_current_password;

  /// No description provided for @please_enter_new_password.
  ///
  /// In en, this message translates to:
  /// **'Please enter a new password'**
  String get please_enter_new_password;

  /// No description provided for @password_min_length.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters'**
  String get password_min_length;

  /// No description provided for @passwords_dont_match.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwords_dont_match;

  /// No description provided for @new_password_different.
  ///
  /// In en, this message translates to:
  /// **'New password must be different from current password'**
  String get new_password_different;

  /// No description provided for @password_change_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to change password'**
  String get password_change_failed;

  /// No description provided for @password_change_error.
  ///
  /// In en, this message translates to:
  /// **'Error changing password'**
  String get password_change_error;

  /// No description provided for @profile_update_error.
  ///
  /// In en, this message translates to:
  /// **'Error updating profile'**
  String get profile_update_error;

  /// No description provided for @profile_update_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update profile'**
  String get profile_update_failed;

  /// No description provided for @biometric_not_supported.
  ///
  /// In en, this message translates to:
  /// **'biometrics not supported on this device'**
  String get biometric_not_supported;

  /// No description provided for @login_title.
  ///
  /// In en, this message translates to:
  /// **'Welcome back!'**
  String get login_title;

  /// No description provided for @login_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to continue'**
  String get login_subtitle;

  /// No description provided for @sign_in.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get sign_in;

  /// No description provided for @remember_me.
  ///
  /// In en, this message translates to:
  /// **'Remember me'**
  String get remember_me;

  /// No description provided for @forgot_password.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgot_password;

  /// No description provided for @dont_have_account.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? '**
  String get dont_have_account;

  /// No description provided for @sign_up.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get sign_up;

  /// No description provided for @sign_in_with_biometrics.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Biometrics'**
  String get sign_in_with_biometrics;

  /// No description provided for @sign_in_with_google.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get sign_in_with_google;

  /// No description provided for @enter_email.
  ///
  /// In en, this message translates to:
  /// **'Enter your email'**
  String get enter_email;

  /// No description provided for @enter_password.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get enter_password;

  /// No description provided for @create_account.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get create_account;

  /// No description provided for @register_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Join El-Mostawsaf for better health'**
  String get register_subtitle;

  /// No description provided for @enter_full_name.
  ///
  /// In en, this message translates to:
  /// **'Enter your full name'**
  String get enter_full_name;

  /// No description provided for @confirm_your_password.
  ///
  /// In en, this message translates to:
  /// **'Confirm your password'**
  String get confirm_your_password;

  /// No description provided for @i_agree_to.
  ///
  /// In en, this message translates to:
  /// **'I agree to the '**
  String get i_agree_to;

  /// No description provided for @terms_of_service.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get terms_of_service;

  /// No description provided for @and.
  ///
  /// In en, this message translates to:
  /// **' and '**
  String get and;

  /// No description provided for @already_have_account.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? '**
  String get already_have_account;

  /// No description provided for @reset_password.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get reset_password;

  /// No description provided for @forgot_password_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address and we\'ll send you instructions to reset your password'**
  String get forgot_password_subtitle;

  /// No description provided for @send_reset_link.
  ///
  /// In en, this message translates to:
  /// **'Send Reset Link'**
  String get send_reset_link;

  /// No description provided for @back_to_login.
  ///
  /// In en, this message translates to:
  /// **'Back to Login'**
  String get back_to_login;

  /// No description provided for @email_sent.
  ///
  /// In en, this message translates to:
  /// **'Email Sent!'**
  String get email_sent;

  /// No description provided for @reset_email_sent_to.
  ///
  /// In en, this message translates to:
  /// **'We\'ve sent password reset instructions to:'**
  String get reset_email_sent_to;

  /// No description provided for @check_email_message.
  ///
  /// In en, this message translates to:
  /// **'Please check your email and follow the instructions to reset your password.'**
  String get check_email_message;

  /// No description provided for @resend_email.
  ///
  /// In en, this message translates to:
  /// **'Resend Email'**
  String get resend_email;

  /// No description provided for @please_enter_email.
  ///
  /// In en, this message translates to:
  /// **'Please enter your email'**
  String get please_enter_email;

  /// No description provided for @please_enter_valid_email.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email'**
  String get please_enter_valid_email;

  /// No description provided for @please_enter_password.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password'**
  String get please_enter_password;

  /// No description provided for @please_confirm_password.
  ///
  /// In en, this message translates to:
  /// **'Please confirm your password'**
  String get please_confirm_password;

  /// No description provided for @please_accept_terms.
  ///
  /// In en, this message translates to:
  /// **'Please accept the terms and conditions'**
  String get please_accept_terms;

  /// No description provided for @login_failed.
  ///
  /// In en, this message translates to:
  /// **'Login failed'**
  String get login_failed;

  /// No description provided for @registration_failed.
  ///
  /// In en, this message translates to:
  /// **'Registration failed'**
  String get registration_failed;

  /// No description provided for @biometric_failed.
  ///
  /// In en, this message translates to:
  /// **'Biometric authentication failed'**
  String get biometric_failed;

  /// No description provided for @reset_password_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to send reset email. Please try again.'**
  String get reset_password_failed;

  /// No description provided for @welcome_back.
  ///
  /// In en, this message translates to:
  /// **'Welcome back,'**
  String get welcome_back;

  /// No description provided for @how_feeling_today.
  ///
  /// In en, this message translates to:
  /// **'How are you feeling today?'**
  String get how_feeling_today;

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @appointments.
  ///
  /// In en, this message translates to:
  /// **'Appointments'**
  String get appointments;

  /// No description provided for @ehr.
  ///
  /// In en, this message translates to:
  /// **'EHR'**
  String get ehr;

  /// No description provided for @connect_health_device.
  ///
  /// In en, this message translates to:
  /// **'Connect Health Device'**
  String get connect_health_device;

  /// No description provided for @scanning_devices.
  ///
  /// In en, this message translates to:
  /// **'Scanning for available health devices...'**
  String get scanning_devices;

  /// No description provided for @select_device.
  ///
  /// In en, this message translates to:
  /// **'Select Device'**
  String get select_device;

  /// No description provided for @unknown_device.
  ///
  /// In en, this message translates to:
  /// **'Unknown Device'**
  String get unknown_device;

  /// No description provided for @no_device_nearby_message.
  ///
  /// In en, this message translates to:
  /// **'No health devices were found nearby. Make sure your device is turned on and in pairing mode.'**
  String get no_device_nearby_message;

  /// No description provided for @health_score.
  ///
  /// In en, this message translates to:
  /// **'Health Score'**
  String get health_score;

  /// No description provided for @avg_heart_rate.
  ///
  /// In en, this message translates to:
  /// **'Avg Heart Rate'**
  String get avg_heart_rate;

  /// No description provided for @daily_steps.
  ///
  /// In en, this message translates to:
  /// **'Daily Steps'**
  String get daily_steps;

  /// No description provided for @records.
  ///
  /// In en, this message translates to:
  /// **'Records'**
  String get records;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @nav_dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get nav_dashboard;

  /// No description provided for @nav_appointments.
  ///
  /// In en, this message translates to:
  /// **'Appointments'**
  String get nav_appointments;

  /// No description provided for @nav_ehr.
  ///
  /// In en, this message translates to:
  /// **'EHR'**
  String get nav_ehr;

  /// No description provided for @nav_settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get nav_settings;

  /// No description provided for @quick_actions.
  ///
  /// In en, this message translates to:
  /// **'Quick Actions'**
  String get quick_actions;

  /// No description provided for @live_data.
  ///
  /// In en, this message translates to:
  /// **'Live Data'**
  String get live_data;

  /// No description provided for @find_doctors.
  ///
  /// In en, this message translates to:
  /// **'Find Doctors'**
  String get find_doctors;

  /// No description provided for @my_appointments.
  ///
  /// In en, this message translates to:
  /// **'My Appointments'**
  String get my_appointments;

  /// No description provided for @search_placeholder.
  ///
  /// In en, this message translates to:
  /// **'Search by name or specialty...'**
  String get search_placeholder;

  /// No description provided for @book_btn.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get book_btn;

  /// No description provided for @type_message.
  ///
  /// In en, this message translates to:
  /// **'Type a message...'**
  String get type_message;

  /// No description provided for @status_online.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get status_online;

  /// No description provided for @disconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get disconnected;

  /// No description provided for @disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect;

  /// No description provided for @connect_device.
  ///
  /// In en, this message translates to:
  /// **'Connect Device'**
  String get connect_device;

  /// No description provided for @heart_rate.
  ///
  /// In en, this message translates to:
  /// **'Heart Rate'**
  String get heart_rate;

  /// No description provided for @blood_pressure.
  ///
  /// In en, this message translates to:
  /// **'Blood Pressure'**
  String get blood_pressure;

  /// No description provided for @oxygen.
  ///
  /// In en, this message translates to:
  /// **'Oxygen'**
  String get oxygen;

  /// No description provided for @steps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get steps;

  /// No description provided for @last_updated.
  ///
  /// In en, this message translates to:
  /// **'Last updated'**
  String get last_updated;

  /// No description provided for @no_health_device_connected.
  ///
  /// In en, this message translates to:
  /// **'No Health Device Connected'**
  String get no_health_device_connected;

  /// No description provided for @connect_wearable_device.
  ///
  /// In en, this message translates to:
  /// **'Connect a wearable device to see live health data'**
  String get connect_wearable_device;

  /// No description provided for @ai_health_assistant.
  ///
  /// In en, this message translates to:
  /// **'AI Health Assistant'**
  String get ai_health_assistant;

  /// No description provided for @ai_welcome_title.
  ///
  /// In en, this message translates to:
  /// **'Welcome to AI Health Assistant'**
  String get ai_welcome_title;

  /// No description provided for @ai_welcome_subtitle.
  ///
  /// In en, this message translates to:
  /// **'I\'m here to help you with health-related questions, provide wellness tips, and analyze your health data. How can I assist you today?'**
  String get ai_welcome_subtitle;

  /// No description provided for @ai_quick_action_heart_health.
  ///
  /// In en, this message translates to:
  /// **'How can I improve my heart health?'**
  String get ai_quick_action_heart_health;

  /// No description provided for @ai_quick_action_exercise.
  ///
  /// In en, this message translates to:
  /// **'What are the benefits of regular exercise?'**
  String get ai_quick_action_exercise;

  /// No description provided for @ai_quick_action_water.
  ///
  /// In en, this message translates to:
  /// **'How much water should I drink daily?'**
  String get ai_quick_action_water;

  /// No description provided for @ai_quick_action_sleep.
  ///
  /// In en, this message translates to:
  /// **'What are signs of good sleep quality?'**
  String get ai_quick_action_sleep;

  /// No description provided for @instant_consult.
  ///
  /// In en, this message translates to:
  /// **'Instant Consult'**
  String get instant_consult;

  /// No description provided for @ai_chat.
  ///
  /// In en, this message translates to:
  /// **'AI Chat'**
  String get ai_chat;

  /// No description provided for @health_records.
  ///
  /// In en, this message translates to:
  /// **'Health Records'**
  String get health_records;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @supervisor.
  ///
  /// In en, this message translates to:
  /// **'Supervisor'**
  String get supervisor;

  /// No description provided for @pediatrics.
  ///
  /// In en, this message translates to:
  /// **'Pediatrics'**
  String get pediatrics;

  /// No description provided for @no_doctors_found.
  ///
  /// In en, this message translates to:
  /// **'No doctors found'**
  String get no_doctors_found;

  /// No description provided for @adjust_search_criteria.
  ///
  /// In en, this message translates to:
  /// **'Try adjusting your search criteria'**
  String get adjust_search_criteria;

  /// No description provided for @no_appointments_yet.
  ///
  /// In en, this message translates to:
  /// **'No appointments yet'**
  String get no_appointments_yet;

  /// No description provided for @book_appointment_start.
  ///
  /// In en, this message translates to:
  /// **'Book an appointment with a doctor to get started'**
  String get book_appointment_start;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get phone;

  /// No description provided for @enter_phone.
  ///
  /// In en, this message translates to:
  /// **'Enter your phone number'**
  String get enter_phone;

  /// No description provided for @please_enter_phone.
  ///
  /// In en, this message translates to:
  /// **'Please enter your phone number'**
  String get please_enter_phone;

  /// No description provided for @invalid_phone.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid phone number'**
  String get invalid_phone;

  /// No description provided for @cardiology.
  ///
  /// In en, this message translates to:
  /// **'Cardiology'**
  String get cardiology;

  /// No description provided for @general_medicine.
  ///
  /// In en, this message translates to:
  /// **'General Medicine'**
  String get general_medicine;

  /// No description provided for @orthopedics.
  ///
  /// In en, this message translates to:
  /// **'Orthopedics'**
  String get orthopedics;

  /// No description provided for @dermatology.
  ///
  /// In en, this message translates to:
  /// **'Dermatology'**
  String get dermatology;

  /// No description provided for @neurology.
  ///
  /// In en, this message translates to:
  /// **'Neurology'**
  String get neurology;

  /// No description provided for @ophthalmology.
  ///
  /// In en, this message translates to:
  /// **'Ophthalmology'**
  String get ophthalmology;

  /// No description provided for @dentistry.
  ///
  /// In en, this message translates to:
  /// **'Dentistry'**
  String get dentistry;

  /// No description provided for @gynecology.
  ///
  /// In en, this message translates to:
  /// **'Gynecology'**
  String get gynecology;

  /// No description provided for @psychiatry.
  ///
  /// In en, this message translates to:
  /// **'Psychiatry'**
  String get psychiatry;

  /// No description provided for @ent.
  ///
  /// In en, this message translates to:
  /// **'ENT'**
  String get ent;

  /// No description provided for @general_surgery.
  ///
  /// In en, this message translates to:
  /// **'General Surgery'**
  String get general_surgery;

  /// No description provided for @urology.
  ///
  /// In en, this message translates to:
  /// **'Urology'**
  String get urology;

  /// No description provided for @pulmonology.
  ///
  /// In en, this message translates to:
  /// **'Pulmonology'**
  String get pulmonology;

  /// No description provided for @endocrinology.
  ///
  /// In en, this message translates to:
  /// **'Endocrinology'**
  String get endocrinology;

  /// No description provided for @available.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get available;

  /// No description provided for @busy.
  ///
  /// In en, this message translates to:
  /// **'Busy'**
  String get busy;

  /// No description provided for @doctor_info_title.
  ///
  /// In en, this message translates to:
  /// **'Doctor Information'**
  String get doctor_info_title;

  /// No description provided for @specialty.
  ///
  /// In en, this message translates to:
  /// **'Specialty'**
  String get specialty;

  /// No description provided for @experience.
  ///
  /// In en, this message translates to:
  /// **'Experience'**
  String get experience;

  /// No description provided for @rating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get rating;

  /// No description provided for @patients.
  ///
  /// In en, this message translates to:
  /// **'patients'**
  String get patients;

  /// No description provided for @consultation_fee.
  ///
  /// In en, this message translates to:
  /// **'Consultation Fee'**
  String get consultation_fee;

  /// No description provided for @response_time.
  ///
  /// In en, this message translates to:
  /// **'Response Time'**
  String get response_time;

  /// No description provided for @about_doctor.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about_doctor;

  /// No description provided for @education.
  ///
  /// In en, this message translates to:
  /// **'Education'**
  String get education;

  /// No description provided for @certifications.
  ///
  /// In en, this message translates to:
  /// **'Certifications'**
  String get certifications;

  /// No description provided for @book_appointment_title.
  ///
  /// In en, this message translates to:
  /// **'Book Appointment'**
  String get book_appointment_title;

  /// No description provided for @select_date.
  ///
  /// In en, this message translates to:
  /// **'Select Date'**
  String get select_date;

  /// No description provided for @select_time.
  ///
  /// In en, this message translates to:
  /// **'Select Time'**
  String get select_time;

  /// No description provided for @no_slots_available.
  ///
  /// In en, this message translates to:
  /// **'No slots defined for this date.'**
  String get no_slots_available;

  /// No description provided for @additional_info.
  ///
  /// In en, this message translates to:
  /// **'Additional Information'**
  String get additional_info;

  /// No description provided for @symptoms_label.
  ///
  /// In en, this message translates to:
  /// **'Symptoms (Optional)'**
  String get symptoms_label;

  /// No description provided for @symptoms_hint.
  ///
  /// In en, this message translates to:
  /// **'Describe your symptoms...'**
  String get symptoms_hint;

  /// No description provided for @notes_label.
  ///
  /// In en, this message translates to:
  /// **'Notes (Optional)'**
  String get notes_label;

  /// No description provided for @notes_hint.
  ///
  /// In en, this message translates to:
  /// **'Any additional notes...'**
  String get notes_hint;

  /// No description provided for @select_date_time_prompt.
  ///
  /// In en, this message translates to:
  /// **'Select Date and Time'**
  String get select_date_time_prompt;

  /// No description provided for @please_select_date_time.
  ///
  /// In en, this message translates to:
  /// **'Please select a date and time first'**
  String get please_select_date_time;

  /// No description provided for @appointment_type.
  ///
  /// In en, this message translates to:
  /// **'Appointment Type'**
  String get appointment_type;

  /// No description provided for @type_disclosure.
  ///
  /// In en, this message translates to:
  /// **'Disclosure'**
  String get type_disclosure;

  /// No description provided for @type_consultation.
  ///
  /// In en, this message translates to:
  /// **'Consultation'**
  String get type_consultation;

  /// No description provided for @select_appointment_type.
  ///
  /// In en, this message translates to:
  /// **'Select Appointment Type'**
  String get select_appointment_type;

  /// No description provided for @appointment_booked_success.
  ///
  /// In en, this message translates to:
  /// **'Appointment booked successfully!'**
  String get appointment_booked_success;

  /// No description provided for @failed_to_book_appointment.
  ///
  /// In en, this message translates to:
  /// **'Failed to book appointment'**
  String get failed_to_book_appointment;

  /// No description provided for @doctor_details_title.
  ///
  /// In en, this message translates to:
  /// **'Doctor Details'**
  String get doctor_details_title;

  /// No description provided for @failed_to_load_details.
  ///
  /// In en, this message translates to:
  /// **'Failed to load doctor details'**
  String get failed_to_load_details;

  /// No description provided for @mon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get mon;

  /// No description provided for @tue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get tue;

  /// No description provided for @wed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get wed;

  /// No description provided for @thu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get thu;

  /// No description provided for @fri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get fri;

  /// No description provided for @sat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get sat;

  /// No description provided for @sun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get sun;

  /// No description provided for @waiting_first_packet.
  ///
  /// In en, this message translates to:
  /// **'Connecting & Waiting for first packet...'**
  String get waiting_first_packet;

  /// No description provided for @power_saving_mode.
  ///
  /// In en, this message translates to:
  /// **'Band is in Power-Saving Mode. Next scan soon.'**
  String get power_saving_mode;

  /// No description provided for @place_finger_sensor.
  ///
  /// In en, this message translates to:
  /// **'Place finger on sensor to read vitals.'**
  String get place_finger_sensor;

  /// No description provided for @battery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get battery;

  /// No description provided for @reading_data.
  ///
  /// In en, this message translates to:
  /// **'Reading data...'**
  String get reading_data;

  /// No description provided for @wear_band_wait.
  ///
  /// In en, this message translates to:
  /// **'Please wear the band and wait a moment for data collection'**
  String get wear_band_wait;

  /// No description provided for @status_pending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get status_pending;

  /// No description provided for @status_confirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get status_confirmed;

  /// No description provided for @status_scheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get status_scheduled;

  /// No description provided for @status_completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get status_completed;

  /// No description provided for @status_cancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get status_cancelled;

  /// No description provided for @status_ignored.
  ///
  /// In en, this message translates to:
  /// **'Ignored'**
  String get status_ignored;

  /// No description provided for @fee_prefix.
  ///
  /// In en, this message translates to:
  /// **'Fee: '**
  String get fee_prefix;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @edit_appointment.
  ///
  /// In en, this message translates to:
  /// **'Reschedule'**
  String get edit_appointment;

  /// No description provided for @cancel_appointment.
  ///
  /// In en, this message translates to:
  /// **'Cancel Appointment'**
  String get cancel_appointment;

  /// No description provided for @upcoming_appointments.
  ///
  /// In en, this message translates to:
  /// **'Upcoming Appointments'**
  String get upcoming_appointments;

  /// No description provided for @view_all.
  ///
  /// In en, this message translates to:
  /// **'View All'**
  String get view_all;

  /// No description provided for @no_upcoming_appointments.
  ///
  /// In en, this message translates to:
  /// **'No upcoming appointments'**
  String get no_upcoming_appointments;

  /// No description provided for @retry_btn.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry_btn;

  /// No description provided for @error_loading_data.
  ///
  /// In en, this message translates to:
  /// **'An error occurred while loading data'**
  String get error_loading_data;

  /// No description provided for @failed_connect_server.
  ///
  /// In en, this message translates to:
  /// **'Failed to connect to server'**
  String get failed_connect_server;

  /// No description provided for @no_internet.
  ///
  /// In en, this message translates to:
  /// **'No internet connection'**
  String get no_internet;

  /// No description provided for @check_internet.
  ///
  /// In en, this message translates to:
  /// **'Please check your internet connection'**
  String get check_internet;

  /// No description provided for @instant_consultation.
  ///
  /// In en, this message translates to:
  /// **'Instant Consultation'**
  String get instant_consultation;

  /// No description provided for @no_doctors_available_specialty.
  ///
  /// In en, this message translates to:
  /// **'No doctors are currently available in this specialty'**
  String get no_doctors_available_specialty;

  /// No description provided for @please_try_again_later.
  ///
  /// In en, this message translates to:
  /// **'Please try again later'**
  String get please_try_again_later;

  /// No description provided for @unknown_doctor.
  ///
  /// In en, this message translates to:
  /// **'Unknown Doctor'**
  String get unknown_doctor;

  /// No description provided for @available_now.
  ///
  /// In en, this message translates to:
  /// **'Available Now'**
  String get available_now;

  /// No description provided for @busy_now.
  ///
  /// In en, this message translates to:
  /// **'Busy Now'**
  String get busy_now;

  /// No description provided for @offline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offline;

  /// No description provided for @waiting_queue.
  ///
  /// In en, this message translates to:
  /// **'Waiting: {count} patients'**
  String waiting_queue(Object count);

  /// No description provided for @please_login_to_call.
  ///
  /// In en, this message translates to:
  /// **'Please login first to call the doctor'**
  String get please_login_to_call;

  /// No description provided for @instant_call.
  ///
  /// In en, this message translates to:
  /// **'Instant Call'**
  String get instant_call;

  /// No description provided for @enter_waiting_room.
  ///
  /// In en, this message translates to:
  /// **'Enter Waiting Room'**
  String get enter_waiting_room;

  /// No description provided for @edit_booking_appointment.
  ///
  /// In en, this message translates to:
  /// **'Edit Booking Appointment'**
  String get edit_booking_appointment;

  /// No description provided for @choose_new_date.
  ///
  /// In en, this message translates to:
  /// **'Select new date'**
  String get choose_new_date;

  /// No description provided for @choose_suitable_time.
  ///
  /// In en, this message translates to:
  /// **'Select a suitable time'**
  String get choose_suitable_time;

  /// No description provided for @no_slots_day.
  ///
  /// In en, this message translates to:
  /// **'No slots available on this day'**
  String get no_slots_day;

  /// No description provided for @confirm_edit.
  ///
  /// In en, this message translates to:
  /// **'Confirm Edit'**
  String get confirm_edit;

  /// No description provided for @daily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get daily;

  /// No description provided for @weekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get weekly;

  /// No description provided for @monthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get monthly;

  /// No description provided for @live_s3_vitals.
  ///
  /// In en, this message translates to:
  /// **'Live Vitals'**
  String get live_s3_vitals;

  /// No description provided for @temperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get temperature;

  /// No description provided for @heart_rate_trend.
  ///
  /// In en, this message translates to:
  /// **'Heart Rate Trend'**
  String get heart_rate_trend;

  /// No description provided for @weekly_heart_rate.
  ///
  /// In en, this message translates to:
  /// **'Weekly Heart Rate'**
  String get weekly_heart_rate;

  /// No description provided for @monthly_heart_rate.
  ///
  /// In en, this message translates to:
  /// **'Monthly Heart Rate'**
  String get monthly_heart_rate;

  /// No description provided for @oxygen_trend.
  ///
  /// In en, this message translates to:
  /// **'Oxygen Trend'**
  String get oxygen_trend;

  /// No description provided for @weekly_oxygen.
  ///
  /// In en, this message translates to:
  /// **'Weekly Oxygen'**
  String get weekly_oxygen;

  /// No description provided for @monthly_oxygen.
  ///
  /// In en, this message translates to:
  /// **'Monthly Oxygen'**
  String get monthly_oxygen;

  /// No description provided for @temperature_trend.
  ///
  /// In en, this message translates to:
  /// **'Temperature Trend'**
  String get temperature_trend;

  /// No description provided for @weekly_temperature.
  ///
  /// In en, this message translates to:
  /// **'Weekly Temperature'**
  String get weekly_temperature;

  /// No description provided for @monthly_temperature.
  ///
  /// In en, this message translates to:
  /// **'Monthly Temperature'**
  String get monthly_temperature;

  /// No description provided for @sleep_quality.
  ///
  /// In en, this message translates to:
  /// **'Sleep Quality'**
  String get sleep_quality;

  /// No description provided for @celsius_unit.
  ///
  /// In en, this message translates to:
  /// **'°C'**
  String get celsius_unit;

  /// No description provided for @bpm_unit.
  ///
  /// In en, this message translates to:
  /// **'bpm'**
  String get bpm_unit;

  /// No description provided for @smart_band_ble.
  ///
  /// In en, this message translates to:
  /// **'Smart Band (BLE)'**
  String get smart_band_ble;

  /// No description provided for @connected_to_val.
  ///
  /// In en, this message translates to:
  /// **'Connected to: {name}'**
  String connected_to_val(Object name);

  /// No description provided for @not_connected_device.
  ///
  /// In en, this message translates to:
  /// **'Not connected to any device'**
  String get not_connected_device;

  /// No description provided for @link_new_band.
  ///
  /// In en, this message translates to:
  /// **'Link New Band'**
  String get link_new_band;

  /// No description provided for @disconnect_device_snack.
  ///
  /// In en, this message translates to:
  /// **'Disconnected from device'**
  String get disconnect_device_snack;

  /// No description provided for @disconnect_action.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect_action;

  /// No description provided for @please_enable_bluetooth.
  ///
  /// In en, this message translates to:
  /// **'Please enable Bluetooth first'**
  String get please_enable_bluetooth;

  /// No description provided for @no_bluetooth_devices_found.
  ///
  /// In en, this message translates to:
  /// **'No nearby Bluetooth devices found'**
  String get no_bluetooth_devices_found;

  /// No description provided for @scan_error.
  ///
  /// In en, this message translates to:
  /// **'Scan error: {error}'**
  String scan_error(Object error);

  /// No description provided for @connected_to_success.
  ///
  /// In en, this message translates to:
  /// **'Connected to {name}'**
  String connected_to_success(Object name);

  /// No description provided for @unexpected_error.
  ///
  /// In en, this message translates to:
  /// **'Unexpected error: {error}'**
  String unexpected_error(Object error);

  /// No description provided for @link_smart_band.
  ///
  /// In en, this message translates to:
  /// **'Link Smart Band'**
  String get link_smart_band;

  /// No description provided for @search_nearby_devices_desc.
  ///
  /// In en, this message translates to:
  /// **'Search for nearby devices and connect'**
  String get search_nearby_devices_desc;

  /// No description provided for @searching_nearby_devices.
  ///
  /// In en, this message translates to:
  /// **'Searching for nearby devices...'**
  String get searching_nearby_devices;

  /// No description provided for @scanning_dots.
  ///
  /// In en, this message translates to:
  /// **'Scanning...'**
  String get scanning_dots;

  /// No description provided for @start_search_devices.
  ///
  /// In en, this message translates to:
  /// **'Start searching for devices'**
  String get start_search_devices;

  /// No description provided for @connect_action.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connect_action;

  /// No description provided for @grant_camera_mic_permission.
  ///
  /// In en, this message translates to:
  /// **'Please grant camera and microphone permissions to start the call'**
  String get grant_camera_mic_permission;

  /// No description provided for @session_or_channel_missing.
  ///
  /// In en, this message translates to:
  /// **'Session token or channel name not available'**
  String get session_or_channel_missing;

  /// No description provided for @video_call_init_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to initialize video call: {error}'**
  String video_call_init_failed(Object error);

  /// No description provided for @specialist_doctor.
  ///
  /// In en, this message translates to:
  /// **'Specialist Doctor'**
  String get specialist_doctor;

  /// No description provided for @connected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get connected;

  /// No description provided for @connecting_doctor.
  ///
  /// In en, this message translates to:
  /// **'Connecting to doctor...'**
  String get connecting_doctor;

  /// No description provided for @waiting_doctor_join.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the doctor to join the clinic...'**
  String get waiting_doctor_join;

  /// No description provided for @please_do_not_close.
  ///
  /// In en, this message translates to:
  /// **'Please do not close this page'**
  String get please_do_not_close;

  /// No description provided for @virtual_clinic_booking.
  ///
  /// In en, this message translates to:
  /// **'Booking your slot in the virtual clinic...'**
  String get virtual_clinic_booking;

  /// No description provided for @about_enter_call.
  ///
  /// In en, this message translates to:
  /// **'You are about to enter a video call with:'**
  String get about_enter_call;

  /// No description provided for @your_current_queue.
  ///
  /// In en, this message translates to:
  /// **'Your current position in queue'**
  String get your_current_queue;

  /// No description provided for @number_prefix.
  ///
  /// In en, this message translates to:
  /// **'No. {number}'**
  String number_prefix(Object number);

  /// No description provided for @estimated_wait_minutes.
  ///
  /// In en, this message translates to:
  /// **'Estimated waiting time: {minutes} minutes'**
  String estimated_wait_minutes(Object minutes);

  /// No description provided for @cancel_leave_queue.
  ///
  /// In en, this message translates to:
  /// **'Cancel & Leave Queue'**
  String get cancel_leave_queue;

  /// No description provided for @confirm_leave.
  ///
  /// In en, this message translates to:
  /// **'Confirm Leave'**
  String get confirm_leave;

  /// No description provided for @confirm_leave_desc.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to cancel the call and leave? You will lose your current position in the queue.'**
  String get confirm_leave_desc;

  /// No description provided for @stay_btn.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get stay_btn;

  /// No description provided for @leave_btn.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leave_btn;

  /// No description provided for @waiting_other_party.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the other party to join...'**
  String get waiting_other_party;

  /// No description provided for @room_name_prefix.
  ///
  /// In en, this message translates to:
  /// **'Room: {name}'**
  String room_name_prefix(Object name);

  /// No description provided for @starting_instant_call.
  ///
  /// In en, this message translates to:
  /// **'Starting instant video call...'**
  String get starting_instant_call;

  /// No description provided for @waiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get waiting;

  /// No description provided for @failed_save_data_try.
  ///
  /// In en, this message translates to:
  /// **'Failed to save data. Please try again.'**
  String get failed_save_data_try;

  /// No description provided for @basic_measurements.
  ///
  /// In en, this message translates to:
  /// **'Basic Measurements'**
  String get basic_measurements;

  /// No description provided for @enter_basic_measurements_desc.
  ///
  /// In en, this message translates to:
  /// **'Enter your basic measurements to help the AI'**
  String get enter_basic_measurements_desc;

  /// No description provided for @height_cm.
  ///
  /// In en, this message translates to:
  /// **'Height (cm)'**
  String get height_cm;

  /// No description provided for @height_example.
  ///
  /// In en, this message translates to:
  /// **'Example: 175'**
  String get height_example;

  /// No description provided for @weight_kg.
  ///
  /// In en, this message translates to:
  /// **'Weight (kg)'**
  String get weight_kg;

  /// No description provided for @weight_example.
  ///
  /// In en, this message translates to:
  /// **'Example: 70'**
  String get weight_example;

  /// No description provided for @blood_type.
  ///
  /// In en, this message translates to:
  /// **'Blood Type'**
  String get blood_type;

  /// No description provided for @chronic_diseases.
  ///
  /// In en, this message translates to:
  /// **'Chronic Diseases'**
  String get chronic_diseases;

  /// No description provided for @chronic_diseases_desc.
  ///
  /// In en, this message translates to:
  /// **'Add chronic diseases and allergies if any'**
  String get chronic_diseases_desc;

  /// No description provided for @chronic_diseases_title.
  ///
  /// In en, this message translates to:
  /// **'Chronic Diseases'**
  String get chronic_diseases_title;

  /// No description provided for @chronic_diseases_example.
  ///
  /// In en, this message translates to:
  /// **'Example: diabetes...'**
  String get chronic_diseases_example;

  /// No description provided for @allergies.
  ///
  /// In en, this message translates to:
  /// **'Allergies'**
  String get allergies;

  /// No description provided for @allergies_example.
  ///
  /// In en, this message translates to:
  /// **'Example: penicillin, peanuts...'**
  String get allergies_example;

  /// No description provided for @current_medications.
  ///
  /// In en, this message translates to:
  /// **'Current Medications'**
  String get current_medications;

  /// No description provided for @current_medications_desc.
  ///
  /// In en, this message translates to:
  /// **'Add medications you are currently taking'**
  String get current_medications_desc;

  /// No description provided for @no_medications_added.
  ///
  /// In en, this message translates to:
  /// **'No medications added'**
  String get no_medications_added;

  /// No description provided for @prev_btn.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get prev_btn;

  /// No description provided for @save_continue.
  ///
  /// In en, this message translates to:
  /// **'Save & Continue'**
  String get save_continue;

  /// No description provided for @next_btn.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next_btn;

  /// No description provided for @please_analyze_image_precision.
  ///
  /// In en, this message translates to:
  /// **'Please analyze this medical image and extract the diagnosis accurately'**
  String get please_analyze_image_precision;

  /// No description provided for @failed_load_image_error.
  ///
  /// In en, this message translates to:
  /// **'Failed to load image: {error}'**
  String failed_load_image_error(Object error);

  /// No description provided for @please_analyze_pdf_precision.
  ///
  /// In en, this message translates to:
  /// **'Please analyze this medical document and extract results and recommendations accurately'**
  String get please_analyze_pdf_precision;

  /// No description provided for @failed_load_pdf_error.
  ///
  /// In en, this message translates to:
  /// **'Failed to load document: {error}'**
  String failed_load_pdf_error(Object error);

  /// No description provided for @attach_medical_doc.
  ///
  /// In en, this message translates to:
  /// **'Attach Medical Document'**
  String get attach_medical_doc;

  /// No description provided for @attach_pdf_report.
  ///
  /// In en, this message translates to:
  /// **'Attach Medical Report (PDF)'**
  String get attach_pdf_report;

  /// No description provided for @choose_gallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from Gallery'**
  String get choose_gallery;

  /// No description provided for @pdf_analysis_results.
  ///
  /// In en, this message translates to:
  /// **'AI Analysis of PDF Report'**
  String get pdf_analysis_results;

  /// No description provided for @pdf_analysis_success.
  ///
  /// In en, this message translates to:
  /// **'Document successfully analyzed by AI'**
  String get pdf_analysis_success;

  /// No description provided for @ai_report_diagnosis.
  ///
  /// In en, this message translates to:
  /// **'📝 Suggested Report and Diagnosis:'**
  String get ai_report_diagnosis;

  /// No description provided for @ai_advisory_disclaimer.
  ///
  /// In en, this message translates to:
  /// **'Warning: This analysis is for guidance only and does not replace consulting a specialist doctor.'**
  String get ai_advisory_disclaimer;

  /// No description provided for @ok_got_it.
  ///
  /// In en, this message translates to:
  /// **'OK, I understand'**
  String get ok_got_it;

  /// No description provided for @analyzing_pdf_ai.
  ///
  /// In en, this message translates to:
  /// **'Analyzing medical document with AI...'**
  String get analyzing_pdf_ai;

  /// No description provided for @image_analysis_results.
  ///
  /// In en, this message translates to:
  /// **'AI Analysis of Medical Report & Imaging'**
  String get image_analysis_results;

  /// No description provided for @clear_chat_title.
  ///
  /// In en, this message translates to:
  /// **'Clear Conversation'**
  String get clear_chat_title;

  /// No description provided for @clear_chat_confirmation.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete all messages in this session?'**
  String get clear_chat_confirmation;

  /// No description provided for @delete_now.
  ///
  /// In en, this message translates to:
  /// **'Delete Now'**
  String get delete_now;

  /// No description provided for @ai_consultant_doctor.
  ///
  /// In en, this message translates to:
  /// **'AI Consultant Doctor'**
  String get ai_consultant_doctor;

  /// No description provided for @new_chat_tooltip.
  ///
  /// In en, this message translates to:
  /// **'New Chat'**
  String get new_chat_tooltip;

  /// No description provided for @clear_chat_tooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear Chat'**
  String get clear_chat_tooltip;

  /// No description provided for @how_can_i_help_today.
  ///
  /// In en, this message translates to:
  /// **'How can I help you today?'**
  String get how_can_i_help_today;

  /// No description provided for @ask_any_medical_question.
  ///
  /// In en, this message translates to:
  /// **'Ask any medical question, or upload an image of x-rays/reports for instant analysis.'**
  String get ask_any_medical_question;

  /// No description provided for @diagnose_symptoms.
  ///
  /// In en, this message translates to:
  /// **'🌡️ Diagnose Symptoms'**
  String get diagnose_symptoms;

  /// No description provided for @diagnose_symptoms_desc.
  ///
  /// In en, this message translates to:
  /// **'I have a severe headache and mild fever...'**
  String get diagnose_symptoms_desc;

  /// No description provided for @diagnose_symptoms_prompt.
  ///
  /// In en, this message translates to:
  /// **'I have been experiencing a persistent severe headache with a mild fever for two days. What are the possible causes and what should I do?'**
  String get diagnose_symptoms_prompt;

  /// No description provided for @read_lab_results.
  ///
  /// In en, this message translates to:
  /// **'📑 Read Lab Results'**
  String get read_lab_results;

  /// No description provided for @read_lab_results_desc.
  ///
  /// In en, this message translates to:
  /// **'I want to interpret my CBC blood test...'**
  String get read_lab_results_desc;

  /// No description provided for @read_lab_results_prompt.
  ///
  /// In en, this message translates to:
  /// **'I would like to upload an image of my CBC blood test results. Can you interpret the basic indicators for me?'**
  String get read_lab_results_prompt;

  /// No description provided for @smart_assistant.
  ///
  /// In en, this message translates to:
  /// **'Smart Assistant'**
  String get smart_assistant;

  /// No description provided for @smart_assistant_greeting.
  ///
  /// In en, this message translates to:
  /// **'Hello champ! What are you feeling?'**
  String get smart_assistant_greeting;

  /// No description provided for @smart_assistant_capabilities.
  ///
  /// In en, this message translates to:
  /// **'I can help you diagnose symptoms, read analysis results, or answer your medical queries.'**
  String get smart_assistant_capabilities;

  /// No description provided for @write_symptoms_hint.
  ///
  /// In en, this message translates to:
  /// **'Write your symptoms or queries here...'**
  String get write_symptoms_hint;

  /// No description provided for @message_copied_success.
  ///
  /// In en, this message translates to:
  /// **'Message copied successfully'**
  String get message_copied_success;

  /// No description provided for @medical_consultation_ai.
  ///
  /// In en, this message translates to:
  /// **'Medical consultation from AI assistant'**
  String get medical_consultation_ai;

  /// No description provided for @copy_tooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy_tooltip;

  /// No description provided for @stop_audio_tooltip.
  ///
  /// In en, this message translates to:
  /// **'Stop Audio'**
  String get stop_audio_tooltip;

  /// No description provided for @read_audio_tooltip.
  ///
  /// In en, this message translates to:
  /// **'Read Aloud'**
  String get read_audio_tooltip;

  /// No description provided for @share_consultation_tooltip.
  ///
  /// In en, this message translates to:
  /// **'Share Consultation'**
  String get share_consultation_tooltip;

  /// No description provided for @medical_attachment.
  ///
  /// In en, this message translates to:
  /// **'Medical Attachment'**
  String get medical_attachment;

  /// No description provided for @failed_load_attached_image.
  ///
  /// In en, this message translates to:
  /// **'Failed to load attached image'**
  String get failed_load_attached_image;

  /// No description provided for @how_reached_conclusion.
  ///
  /// In en, this message translates to:
  /// **'How did you reach this medical conclusion?'**
  String get how_reached_conclusion;

  /// No description provided for @explainable_ai_title.
  ///
  /// In en, this message translates to:
  /// **'Explainable Medical Analysis (XAI)'**
  String get explainable_ai_title;

  /// No description provided for @explainable_ai_subtitle.
  ///
  /// In en, this message translates to:
  /// **'This report explains the medical reasoning behind the findings'**
  String get explainable_ai_subtitle;

  /// No description provided for @medical_pdf_preview.
  ///
  /// In en, this message translates to:
  /// **'Medical PDF Report • Tap to preview'**
  String get medical_pdf_preview;

  /// No description provided for @file_not_found_local.
  ///
  /// In en, this message translates to:
  /// **'File not found locally'**
  String get file_not_found_local;

  /// No description provided for @failed_open_pdf.
  ///
  /// In en, this message translates to:
  /// **'Failed to open PDF file: {error}'**
  String failed_open_pdf(Object error);

  /// No description provided for @start_checkup_video.
  ///
  /// In en, this message translates to:
  /// **'Start Checkup (Video Call)'**
  String get start_checkup_video;

  /// No description provided for @cancel_appointment_confirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to cancel this appointment?'**
  String get cancel_appointment_confirm;

  /// No description provided for @cancel_appointment_success.
  ///
  /// In en, this message translates to:
  /// **'Appointment cancelled successfully'**
  String get cancel_appointment_success;

  /// No description provided for @cancel_appointment_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to cancel appointment'**
  String get cancel_appointment_failed;

  /// No description provided for @confirm_cancellation.
  ///
  /// In en, this message translates to:
  /// **'Confirm Cancellation'**
  String get confirm_cancellation;

  /// No description provided for @failed_load_doctor_info.
  ///
  /// In en, this message translates to:
  /// **'Failed to load doctor information'**
  String get failed_load_doctor_info;

  /// No description provided for @edit_appointment_success.
  ///
  /// In en, this message translates to:
  /// **'Appointment updated successfully'**
  String get edit_appointment_success;

  /// No description provided for @edit_appointment_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update appointment'**
  String get edit_appointment_failed;

  /// No description provided for @ai_quick_action_medication_title.
  ///
  /// In en, this message translates to:
  /// **'💊 Medication Query'**
  String get ai_quick_action_medication_title;

  /// No description provided for @ai_quick_action_medication_desc.
  ///
  /// In en, this message translates to:
  /// **'Paracetamol interactions with...'**
  String get ai_quick_action_medication_desc;

  /// No description provided for @ai_quick_action_medication_prompt.
  ///
  /// In en, this message translates to:
  /// **'Are there any dangerous interactions or drug combinations when taking paracetamol with aspirin together?'**
  String get ai_quick_action_medication_prompt;

  /// No description provided for @ai_quick_action_nutrition_title.
  ///
  /// In en, this message translates to:
  /// **'🥗 Nutrition Tips'**
  String get ai_quick_action_nutrition_title;

  /// No description provided for @ai_quick_action_nutrition_desc.
  ///
  /// In en, this message translates to:
  /// **'Healthy foods to lower cholesterol...'**
  String get ai_quick_action_nutrition_desc;

  /// No description provided for @ai_quick_action_nutrition_prompt.
  ///
  /// In en, this message translates to:
  /// **'What is the best dietary plan and practical tips to help lower LDL (bad) cholesterol in the blood?'**
  String get ai_quick_action_nutrition_prompt;

  /// No description provided for @delete_session_title.
  ///
  /// In en, this message translates to:
  /// **'Delete Chat Session'**
  String get delete_session_title;

  /// No description provided for @delete_session_desc.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to completely delete this conversation from history?'**
  String get delete_session_desc;

  /// No description provided for @delete_btn.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete_btn;

  /// No description provided for @medical_chat_history.
  ///
  /// In en, this message translates to:
  /// **'Medical Chat History'**
  String get medical_chat_history;

  /// No description provided for @start_new_chat.
  ///
  /// In en, this message translates to:
  /// **'Start New Chat'**
  String get start_new_chat;

  /// No description provided for @no_past_chats.
  ///
  /// In en, this message translates to:
  /// **'No past chats found'**
  String get no_past_chats;

  /// No description provided for @chat_session_num.
  ///
  /// In en, this message translates to:
  /// **'Chat Session #{number}'**
  String chat_session_num(Object number);

  /// No description provided for @chat_date_title.
  ///
  /// In en, this message translates to:
  /// **'Chat: {date}'**
  String chat_date_title(Object date);

  /// No description provided for @ask_consultant_hint.
  ///
  /// In en, this message translates to:
  /// **'Ask the consultant doctor...'**
  String get ask_consultant_hint;

  /// No description provided for @default_doctor_name.
  ///
  /// In en, this message translates to:
  /// **'Clinic Doctor'**
  String get default_doctor_name;

  /// No description provided for @analysis_type_review.
  ///
  /// In en, this message translates to:
  /// **'Medical Record Review'**
  String get analysis_type_review;

  /// No description provided for @analysis_type_vitals.
  ///
  /// In en, this message translates to:
  /// **'Vital Signs Review'**
  String get analysis_type_vitals;

  /// No description provided for @pdf_pick_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to pick PDF file: {error}'**
  String pdf_pick_failed(Object error);

  /// No description provided for @image_pick_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to pick/capture image: {error}'**
  String image_pick_failed(Object error);

  /// No description provided for @select_file_or_write_notes.
  ///
  /// In en, this message translates to:
  /// **'Please select a file or enter analysis details manually'**
  String get select_file_or_write_notes;

  /// No description provided for @uploading_and_processing_ai.
  ///
  /// In en, this message translates to:
  /// **'Uploading and processing file with AI...'**
  String get uploading_and_processing_ai;

  /// No description provided for @analyzing_and_merging_history.
  ///
  /// In en, this message translates to:
  /// **'Analyzing document and merging with your medical history...'**
  String get analyzing_and_merging_history;

  /// No description provided for @patient_static_history_prompt.
  ///
  /// In en, this message translates to:
  /// **'Patient\'s static medical history:\n'**
  String get patient_static_history_prompt;

  /// No description provided for @not_specified.
  ///
  /// In en, this message translates to:
  /// **'Not specified'**
  String get not_specified;

  /// No description provided for @no_medical_history_registered.
  ///
  /// In en, this message translates to:
  /// **'No medical history registered currently.\n'**
  String get no_medical_history_registered;

  /// No description provided for @last_past_report_prompt.
  ///
  /// In en, this message translates to:
  /// **'Patient\'s last past report:\n'**
  String get last_past_report_prompt;

  /// No description provided for @report_date_prompt.
  ///
  /// In en, this message translates to:
  /// **'Report dated'**
  String get report_date_prompt;

  /// No description provided for @no_past_reports_prompt.
  ///
  /// In en, this message translates to:
  /// **'No past reports.\n'**
  String get no_past_reports_prompt;

  /// No description provided for @notes_truncated_prompt.
  ///
  /// In en, this message translates to:
  /// **'... [Part of notes truncated]'**
  String get notes_truncated_prompt;

  /// No description provided for @extracted_text_truncated_prompt.
  ///
  /// In en, this message translates to:
  /// **'... [New text truncated to fit limit]'**
  String get extracted_text_truncated_prompt;

  /// No description provided for @past_reports_truncated_prompt.
  ///
  /// In en, this message translates to:
  /// **'... [Some past reports truncated to fit limit]'**
  String get past_reports_truncated_prompt;

  /// No description provided for @past_reports_short_prompt.
  ///
  /// In en, this message translates to:
  /// **'Past reports (shortened).\n'**
  String get past_reports_short_prompt;

  /// No description provided for @new_lab_results_notes_prompt.
  ///
  /// In en, this message translates to:
  /// **'Here are new lab results or notes: '**
  String get new_lab_results_notes_prompt;

  /// No description provided for @extracted_text_file_prompt.
  ///
  /// In en, this message translates to:
  /// **'Extracted text from attached file: '**
  String get extracted_text_file_prompt;

  /// No description provided for @failed_get_ai_response.
  ///
  /// In en, this message translates to:
  /// **'Failed to get response from AI assistant'**
  String get failed_get_ai_response;

  /// No description provided for @integrated_analysis_report.
  ///
  /// In en, this message translates to:
  /// **'Integrated Analysis Report'**
  String get integrated_analysis_report;

  /// No description provided for @ai_analysis_completed_saved.
  ///
  /// In en, this message translates to:
  /// **'AI analysis completed successfully and saved'**
  String get ai_analysis_completed_saved;

  /// No description provided for @analysis_error.
  ///
  /// In en, this message translates to:
  /// **'An error occurred during analysis: {error}'**
  String analysis_error(Object error);

  /// No description provided for @edit_basic_medical_data.
  ///
  /// In en, this message translates to:
  /// **'Edit Basic Medical Data'**
  String get edit_basic_medical_data;

  /// No description provided for @personal_physical_data.
  ///
  /// In en, this message translates to:
  /// **'Personal & Physical Data'**
  String get personal_physical_data;

  /// No description provided for @birth_date.
  ///
  /// In en, this message translates to:
  /// **'Birth Date'**
  String get birth_date;

  /// No description provided for @select_birth_date.
  ///
  /// In en, this message translates to:
  /// **'Select Birth Date'**
  String get select_birth_date;

  /// No description provided for @gender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get gender;

  /// No description provided for @male.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get male;

  /// No description provided for @female.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get female;

  /// No description provided for @professional_social_info.
  ///
  /// In en, this message translates to:
  /// **'Professional & Social Information'**
  String get professional_social_info;

  /// No description provided for @occupation.
  ///
  /// In en, this message translates to:
  /// **'Occupation / Job'**
  String get occupation;

  /// No description provided for @marital_status.
  ///
  /// In en, this message translates to:
  /// **'Marital Status'**
  String get marital_status;

  /// No description provided for @single_status.
  ///
  /// In en, this message translates to:
  /// **'Single'**
  String get single_status;

  /// No description provided for @married_status.
  ///
  /// In en, this message translates to:
  /// **'Married'**
  String get married_status;

  /// No description provided for @divorced_status.
  ///
  /// In en, this message translates to:
  /// **'Divorced'**
  String get divorced_status;

  /// No description provided for @widowed_status.
  ///
  /// In en, this message translates to:
  /// **'Widowed'**
  String get widowed_status;

  /// No description provided for @emergency_contact_info.
  ///
  /// In en, this message translates to:
  /// **'Emergency Contact Details'**
  String get emergency_contact_info;

  /// No description provided for @emergency_contact_name.
  ///
  /// In en, this message translates to:
  /// **'Emergency Contact Name'**
  String get emergency_contact_name;

  /// No description provided for @emergency_contact_phone.
  ///
  /// In en, this message translates to:
  /// **'Emergency Contact Phone'**
  String get emergency_contact_phone;

  /// No description provided for @relation.
  ///
  /// In en, this message translates to:
  /// **'Relationship'**
  String get relation;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @phone_number.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get phone_number;

  /// No description provided for @medical_insurance_info.
  ///
  /// In en, this message translates to:
  /// **'Medical Insurance Details'**
  String get medical_insurance_info;

  /// No description provided for @insurance_provider.
  ///
  /// In en, this message translates to:
  /// **'Insurance Provider'**
  String get insurance_provider;

  /// No description provided for @insurance_number.
  ///
  /// In en, this message translates to:
  /// **'Insurance Policy Number'**
  String get insurance_number;

  /// No description provided for @insurance_company.
  ///
  /// In en, this message translates to:
  /// **'Insurance Company'**
  String get insurance_company;

  /// No description provided for @policy_number.
  ///
  /// In en, this message translates to:
  /// **'Policy Number'**
  String get policy_number;

  /// No description provided for @diseases_prevention_notes.
  ///
  /// In en, this message translates to:
  /// **'Diseases, Prevention & Notes'**
  String get diseases_prevention_notes;

  /// No description provided for @food_drug_allergies.
  ///
  /// In en, this message translates to:
  /// **'Food & Drug Allergies'**
  String get food_drug_allergies;

  /// No description provided for @current_medications_taken.
  ///
  /// In en, this message translates to:
  /// **'Current Medications'**
  String get current_medications_taken;

  /// No description provided for @medications_example.
  ///
  /// In en, this message translates to:
  /// **'Example: Aspirin 100mg...'**
  String get medications_example;

  /// No description provided for @additional_medical_notes.
  ///
  /// In en, this message translates to:
  /// **'Additional Medical Notes'**
  String get additional_medical_notes;

  /// No description provided for @save_data_update.
  ///
  /// In en, this message translates to:
  /// **'Save & Update Data'**
  String get save_data_update;

  /// No description provided for @data_updated_success.
  ///
  /// In en, this message translates to:
  /// **'Data updated successfully'**
  String get data_updated_success;

  /// No description provided for @birth_date_update_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update birth date'**
  String get birth_date_update_failed;

  /// No description provided for @medical_data_save_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save medical data'**
  String get medical_data_save_failed;

  /// No description provided for @ai_report_summary.
  ///
  /// In en, this message translates to:
  /// **'AI Medical Report Summary'**
  String get ai_report_summary;

  /// No description provided for @report_share_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to share report: {error}'**
  String report_share_failed(Object error);

  /// No description provided for @generating_pdf_sharing.
  ///
  /// In en, this message translates to:
  /// **'Generating PDF and sharing...'**
  String get generating_pdf_sharing;

  /// No description provided for @pdf_generation_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to generate PDF: {error}'**
  String pdf_generation_failed(Object error);

  /// No description provided for @medical_record_ai.
  ///
  /// In en, this message translates to:
  /// **'Medical Records & AI'**
  String get medical_record_ai;

  /// No description provided for @extra_medical_profile_details.
  ///
  /// In en, this message translates to:
  /// **'Extra Medical Profile Details'**
  String get extra_medical_profile_details;

  /// No description provided for @emergency_contact.
  ///
  /// In en, this message translates to:
  /// **'Emergency Contact'**
  String get emergency_contact;

  /// No description provided for @medical_insurance.
  ///
  /// In en, this message translates to:
  /// **'Medical Insurance'**
  String get medical_insurance;

  /// No description provided for @extra_notes.
  ///
  /// In en, this message translates to:
  /// **'Extra Notes'**
  String get extra_notes;

  /// No description provided for @basic_vitals_medical_profile.
  ///
  /// In en, this message translates to:
  /// **'Basic Vitals Medical Profile'**
  String get basic_vitals_medical_profile;

  /// No description provided for @edit_basic_data.
  ///
  /// In en, this message translates to:
  /// **'Edit Basic Data'**
  String get edit_basic_data;

  /// No description provided for @age.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get age;

  /// No description provided for @years_old.
  ///
  /// In en, this message translates to:
  /// **'years old'**
  String get years_old;

  /// No description provided for @cm_unit.
  ///
  /// In en, this message translates to:
  /// **'cm'**
  String get cm_unit;

  /// No description provided for @kg_unit.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get kg_unit;

  /// No description provided for @bmi_index.
  ///
  /// In en, this message translates to:
  /// **'BMI Index'**
  String get bmi_index;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @document_lab_analysis.
  ///
  /// In en, this message translates to:
  /// **'Documents & Lab Results Analysis'**
  String get document_lab_analysis;

  /// No description provided for @upload_analysis_desc.
  ///
  /// In en, this message translates to:
  /// **'Upload your medical analysis in image or PDF format for the AI to analyze it completely and link it with your medical history.'**
  String get upload_analysis_desc;

  /// No description provided for @upload_pdf_btn.
  ///
  /// In en, this message translates to:
  /// **'Upload PDF File'**
  String get upload_pdf_btn;

  /// No description provided for @image_gallery_btn.
  ///
  /// In en, this message translates to:
  /// **'Image Gallery'**
  String get image_gallery_btn;

  /// No description provided for @camera_capture_tooltip.
  ///
  /// In en, this message translates to:
  /// **'Camera Capture'**
  String get camera_capture_tooltip;

  /// No description provided for @write_readings_symptoms_hint.
  ///
  /// In en, this message translates to:
  /// **'Or enter analysis readings or symptoms manually (e.g., Hemoglobin 12, Cholesterol 220)...'**
  String get write_readings_symptoms_hint;

  /// No description provided for @currently_analyzing.
  ///
  /// In en, this message translates to:
  /// **'Analyzing now...'**
  String get currently_analyzing;

  /// No description provided for @start_integrated_ai_analysis.
  ///
  /// In en, this message translates to:
  /// **'Start Integrated AI Analysis'**
  String get start_integrated_ai_analysis;

  /// No description provided for @integrated_smart_analysis_report.
  ///
  /// In en, this message translates to:
  /// **'Integrated Smart Medical Analysis Report'**
  String get integrated_smart_analysis_report;

  /// No description provided for @risk_level_value.
  ///
  /// In en, this message translates to:
  /// **'Risk Level: {level}'**
  String risk_level_value(Object level);

  /// No description provided for @share_report.
  ///
  /// In en, this message translates to:
  /// **'Share Report'**
  String get share_report;

  /// No description provided for @export_pdf.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get export_pdf;

  /// No description provided for @ai_analyses.
  ///
  /// In en, this message translates to:
  /// **'AI Analyses'**
  String get ai_analyses;

  /// No description provided for @official_doctors_reports.
  ///
  /// In en, this message translates to:
  /// **'Official Doctors\' Reports'**
  String get official_doctors_reports;

  /// No description provided for @no_ai_reports_saved.
  ///
  /// In en, this message translates to:
  /// **'No AI reports saved currently'**
  String get no_ai_reports_saved;

  /// No description provided for @integrated_medical_analysis.
  ///
  /// In en, this message translates to:
  /// **'Integrated Medical Analysis'**
  String get integrated_medical_analysis;

  /// No description provided for @date_risk_summary.
  ///
  /// In en, this message translates to:
  /// **'Date: {date} | Risk: {risk}'**
  String date_risk_summary(Object date, Object risk);

  /// No description provided for @doctor_review_notes.
  ///
  /// In en, this message translates to:
  /// **'Doctor\'s Review & Notes:'**
  String get doctor_review_notes;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @no_official_doctor_reports.
  ///
  /// In en, this message translates to:
  /// **'No official doctor reports or diagnoses registered'**
  String get no_official_doctor_reports;

  /// No description provided for @diagnosis_value.
  ///
  /// In en, this message translates to:
  /// **'Diagnosis: {diagnosis}'**
  String diagnosis_value(Object diagnosis);

  /// No description provided for @doctor_date_summary.
  ///
  /// In en, this message translates to:
  /// **'Doctor: {doctor} | Date: {date}'**
  String doctor_date_summary(Object date, Object doctor);

  /// No description provided for @diagnosis_notes_meds.
  ///
  /// In en, this message translates to:
  /// **'Diagnosis Notes & Prescribed Medications:'**
  String get diagnosis_notes_meds;

  /// No description provided for @no_additional_notes.
  ///
  /// In en, this message translates to:
  /// **'No additional notes.'**
  String get no_additional_notes;

  /// No description provided for @risk_critical.
  ///
  /// In en, this message translates to:
  /// **'Critical'**
  String get risk_critical;

  /// No description provided for @risk_high.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get risk_high;

  /// No description provided for @risk_medium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get risk_medium;

  /// No description provided for @risk_low.
  ///
  /// In en, this message translates to:
  /// **'Normal / Low'**
  String get risk_low;

  /// No description provided for @edit_profile.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get edit_profile;

  /// No description provided for @email_unchangeable.
  ///
  /// In en, this message translates to:
  /// **'Email cannot be changed'**
  String get email_unchangeable;

  /// No description provided for @save_btn.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save_btn;

  /// No description provided for @close_btn.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close_btn;

  /// No description provided for @enable_biometric_title.
  ///
  /// In en, this message translates to:
  /// **'Enable Biometric Login'**
  String get enable_biometric_title;

  /// No description provided for @enable_biometric_desc.
  ///
  /// In en, this message translates to:
  /// **'You are about to enable biometric login. This will allow you to:'**
  String get enable_biometric_desc;

  /// No description provided for @enable_biometric_bullet1.
  ///
  /// In en, this message translates to:
  /// **'• Login quickly using your fingerprint'**
  String get enable_biometric_bullet1;

  /// No description provided for @enable_biometric_bullet2.
  ///
  /// In en, this message translates to:
  /// **'• Skip entering email and password'**
  String get enable_biometric_bullet2;

  /// No description provided for @enable_biometric_bullet3.
  ///
  /// In en, this message translates to:
  /// **'• Secure access to your health data'**
  String get enable_biometric_bullet3;

  /// No description provided for @enable_biometric_note.
  ///
  /// In en, this message translates to:
  /// **'Note: You must remain logged in for biometric login to work. Make sure your device has biometric authentication set up.'**
  String get enable_biometric_note;

  /// No description provided for @enable_btn.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get enable_btn;

  /// No description provided for @about_desc.
  ///
  /// In en, this message translates to:
  /// **'A smart telemedicine and health tracking app built with Flutter.'**
  String get about_desc;

  /// No description provided for @features.
  ///
  /// In en, this message translates to:
  /// **'Features:'**
  String get features;

  /// No description provided for @feature_ai_chat.
  ///
  /// In en, this message translates to:
  /// **'• AI-powered health chat'**
  String get feature_ai_chat;

  /// No description provided for @feature_bluetooth.
  ///
  /// In en, this message translates to:
  /// **'• Bluetooth device integration'**
  String get feature_bluetooth;

  /// No description provided for @feature_ehr.
  ///
  /// In en, this message translates to:
  /// **'• Electronic health records'**
  String get feature_ehr;

  /// No description provided for @feature_appointments.
  ///
  /// In en, this message translates to:
  /// **'• Doctor appointments'**
  String get feature_appointments;

  /// No description provided for @feature_monitoring.
  ///
  /// In en, this message translates to:
  /// **'• Real-time health monitoring'**
  String get feature_monitoring;

  /// No description provided for @privacy_policy_text.
  ///
  /// In en, this message translates to:
  /// **'Your privacy is important to us. This application collects minimal health data required to provide telemedicine services. All data is encrypted and securely stored. We do not share your personal information with third parties without your explicit consent.\n\nFor more detailed information, please visit our website.'**
  String get privacy_policy_text;

  /// No description provided for @help_support_text.
  ///
  /// In en, this message translates to:
  /// **'Need assistance? We are here to help!'**
  String get help_support_text;

  /// No description provided for @email_not_found.
  ///
  /// In en, this message translates to:
  /// **'Email not found'**
  String get email_not_found;

  /// No description provided for @register_now.
  ///
  /// In en, this message translates to:
  /// **'Register Now'**
  String get register_now;

  /// No description provided for @complete_profile_title.
  ///
  /// In en, this message translates to:
  /// **'Complete Profile'**
  String get complete_profile_title;

  /// No description provided for @complete_profile_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Let us know a bit more about you for better health tracking.'**
  String get complete_profile_subtitle;

  /// No description provided for @day_hint.
  ///
  /// In en, this message translates to:
  /// **'DD'**
  String get day_hint;

  /// No description provided for @month_hint.
  ///
  /// In en, this message translates to:
  /// **'MM'**
  String get month_hint;

  /// No description provided for @year_hint.
  ///
  /// In en, this message translates to:
  /// **'YYYY'**
  String get year_hint;

  /// No description provided for @valid_dob_error.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid Date of Birth'**
  String get valid_dob_error;

  /// No description provided for @failed_save_profile.
  ///
  /// In en, this message translates to:
  /// **'Failed to save profile'**
  String get failed_save_profile;

  /// No description provided for @required_field.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required_field;

  /// No description provided for @optional_field.
  ///
  /// In en, this message translates to:
  /// **'(Optional)'**
  String get optional_field;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {


  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar': return AppLocalizationsAr();
    case 'en': return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.'
  );
}
