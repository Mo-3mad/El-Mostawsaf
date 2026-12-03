import 'package:flutter/material.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/constants.dart';
import '../core/services/background_service.dart';
import 'package:flutter_background_service/flutter_background_service.dart';


class NotificationProvider extends ChangeNotifier {
  bool _notificationsEnabled = true;

  bool get notificationsEnabled => _notificationsEnabled;

  NotificationProvider() {
    _loadNotificationSettings();
  }

  Future<void> _loadNotificationSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _notificationsEnabled =
          prefs.getBool(AppConstants.notificationsKey) ?? true;
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading notification settings: $e');
    }
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    if (_notificationsEnabled == enabled) return;

    _notificationsEnabled = enabled;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppConstants.notificationsKey, enabled);

      // Here you would integrate with actual notification service
      // For example: Firebase Cloud Messaging, local notifications, etc.
      if (enabled) {
        await _enableNotifications();
      } else {
        await _disableNotifications();
      }
    } catch (e) {
      debugPrint('Error saving notification settings: $e');
    }
  }

  Future<void> toggleNotifications(bool enabled) async {
    await setNotificationsEnabled(enabled);
  }

  // Mock notification service methods
  // In a real app, you would integrate with:
  // - Firebase Cloud Messaging for push notifications
  // - flutter_local_notifications for local notifications
  Future<void> _enableNotifications() async {
    await BackgroundService().start();
    debugPrint('Notifications enabled');
  }

  Future<void> _disableNotifications() async {
    FlutterBackgroundService().invoke('stopService');
    debugPrint('Notifications disabled');
  }
}
