import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Notification Service for Health Alerts
///
/// Singleton service managing local notifications
/// Handles initialization, permissions, and health alert delivery
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  /// Notification channels
  static const String _healthAlertChannelId = 'health_alert_channel';
  static const String _healthAlertChannelName = 'Health Alerts';
  static const String _healthAlertChannelDescription =
      'Critical and warning health notifications from AI monitoring';

  /// Initialize notification service
  Future<void> initialize() async {
    if (_isInitialized) {
      debugPrint('[Notification] Already initialized');
      return;
    }

    try {
      debugPrint('[Notification] Initializing...');

      // Android initialization settings
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher', // App icon
      );

      // iOS initialization settings
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const initializationSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      // Initialize plugin
      await _notifications.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      // Create notification channel for Android
      await _createNotificationChannel();

      _isInitialized = true;
      debugPrint('[Notification] ✅ Initialized successfully');
    } catch (e, stackTrace) {
      debugPrint('[Notification] ❌ Initialization failed: $e');
      debugPrint('[Notification] Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Request notification permissions (Android 13+)
  Future<bool> requestPermissions() async {
    try {
      debugPrint('[Notification] Requesting permissions...');

      // Request permissions for Android 13+
      final androidInfo = await _notifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();

      // Request exact alarm permission for Android 12+
      await _notifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestExactAlarmsPermission();

      debugPrint('[Notification] Permission granted: $androidInfo');
      return androidInfo ?? true;
    } catch (e) {
      debugPrint('[Notification] Permission request failed: $e');
      return false;
    }
  }

  /// Show health alert notification
  ///
  /// Parameters:
  /// - [title]: Notification title
  /// - [body]: Notification body/message
  /// - [isCritical]: If true, uses critical priority with sound/vibration
  Future<void> showHealthAlert({
    required String title,
    required String body,
    bool isCritical = false,
  }) async {
    if (!_isInitialized) {
      debugPrint('[Notification] Not initialized, initializing now...');
      await initialize();
    }

    try {
      debugPrint('[Notification] Showing alert: $title');

      final androidDetails = AndroidNotificationDetails(
        _healthAlertChannelId,
        _healthAlertChannelName,
        channelDescription: _healthAlertChannelDescription,
        importance: isCritical ? Importance.max : Importance.high,
        priority: isCritical ? Priority.max : Priority.high,
        ticker: 'Health Alert',
        category: AndroidNotificationCategory.alarm,
        autoCancel: true,
        ongoing: false,
        showWhen: true,
        enableVibration: isCritical,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound(
            'alert'), // Optional custom sound
        styleInformation: BigTextStyleInformation(
          body,
          contentTitle: title,
          summaryText: 'El-Mostawsaf AI Health Monitor',
        ),
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.critical,
      );

      final notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _notifications.show(
        DateTime.now().millisecondsSinceEpoch.remainder(100000), // Unique ID
        title,
        body,
        notificationDetails,
        payload: 'health_alert',
      );

      debugPrint('[Notification] ✅ Alert shown successfully');
    } catch (e) {
      debugPrint('[Notification] ❌ Failed to show alert: $e');
    }
  }

  /// Cancel all notifications
  Future<void> cancelAll() async {
    try {
      await _notifications.cancelAll();
      debugPrint('[Notification] All notifications cancelled');
    } catch (e) {
      debugPrint('[Notification] Failed to cancel notifications: $e');
    }
  }

  /// Cancel specific notification by ID
  Future<void> cancel(int id) async {
    try {
      await _notifications.cancel(id);
      debugPrint('[Notification] Notification $id cancelled');
    } catch (e) {
      debugPrint('[Notification] Failed to cancel notification: $e');
    }
  }

  // ==================== Private Methods ====================

  /// Create Android notification channel
  Future<void> _createNotificationChannel() async {
    const channel = AndroidNotificationChannel(
      _healthAlertChannelId,
      _healthAlertChannelName,
      description: _healthAlertChannelDescription,
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );

    await _notifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    debugPrint('[Notification] Channel created: $_healthAlertChannelName');
  }

  /// Handle notification tap
  void _onNotificationTapped(NotificationResponse response) {
    debugPrint('[Notification] Tapped: ${response.payload}');
    // TODO: Navigate to health screen or AI chat based on payload
  }

  /// Test notification (for debugging)
  Future<void> sendTestNotification() async {
    await showHealthAlert(
      title: 'Test Notification',
      body: 'This is a test notification from El-Mostawsaf AI Health Monitor',
      isCritical: false,
    );
  }
}
