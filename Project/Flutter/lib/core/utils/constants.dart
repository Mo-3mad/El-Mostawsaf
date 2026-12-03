class AppConstants {
  // App Information
  static const String appName = 'El-Mostawsaf';
  static const String appVersion = '1.0.0';

  // API Configuration
  static const String openaiBaseUrl = 'https://api.openai.com/v1';
  static const String openaiModel = 'gpt-3.5-turbo';
  static const int maxTokens = 500;
  static const double temperature = 0.7;

  // Bluetooth Service UUIDs
  static const String heartRateServiceUuid =
      '0000180D-0000-1000-8000-00805F9B34FB';
  static const String heartRateCharacteristicUuid =
      '00002A37-0000-1000-8000-00805F9B34FB';
  static const String bloodPressureServiceUuid =
      '00001810-0000-1000-8000-00805F9B34FB';
  static const String bloodPressureCharacteristicUuid =
      '00002A35-0000-1000-8000-00805F9B34FB';
  static const String oxygenServiceUuid =
      '00001822-0000-1000-8000-00805F9B34FB';
  static const String oxygenCharacteristicUuid =
      '00002A5F-0000-1000-8000-00805F9B34FB';
  static const String temperatureServiceUuid =
      '00001809-0000-1000-8000-00805F9B34FB';
  static const String temperatureCharacteristicUuid =
      '00002A1C-0000-1000-8000-00805F9B34FB';
  static const String stepsServiceUuid = '0000180F-0000-1000-8000-00805F9B34FB';
  static const String stepsCharacteristicUuid =
      '00002A55-0000-1000-8000-00805F9B34FB';

  // Health Thresholds
  static const int normalHeartRateMin = 60;
  static const int normalHeartRateMax = 100;
  static const int normalOxygenSaturationMin = 95;
  static const int normalSystolicMax = 120;
  static const int normalDiastolicMax = 80;

  // UI Constants
  static const double defaultPadding = 16.0;
  static const double cardRadius = 16.0;
  static const double buttonRadius = 12.0;
  static const double inputRadius = 12.0;

  // Animation Durations
  static const Duration shortAnimation = Duration(milliseconds: 200);
  static const Duration mediumAnimation = Duration(milliseconds: 300);
  static const Duration longAnimation = Duration(milliseconds: 500);

  // Storage Keys
  static const String biometricEnabledKey = 'biometric_enabled';
  static const String darkModeKey = 'dark_mode';
  static const String notificationsKey = 'notifications_enabled';

  // Error Messages
  static const String networkError =
      'Network connection error. Please check your internet connection.';
  static const String authError = 'Authentication failed. Please try again.';
  static const String bluetoothError =
      'Bluetooth connection failed. Please try again.';
  static const String apiError = 'API request failed. Please try again later.';

  // Success Messages
  static const String loginSuccess = 'Login successful!';
  static const String registrationSuccess = 'Registration successful!';
  static const String profileUpdateSuccess = 'Profile updated successfully!';
  static const String appointmentBookedSuccess =
      'Appointment booked successfully!';
  static const String deviceConnectedSuccess = 'Device connected successfully!';
}
