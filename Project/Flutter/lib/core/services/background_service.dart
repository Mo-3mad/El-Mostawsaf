import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'bluetooth_service.dart' as app_bluetooth;

class BackgroundService {
  static final BackgroundService _instance = BackgroundService._internal();
  factory BackgroundService() => _instance;
  BackgroundService._internal();

  final FlutterBackgroundService _service = FlutterBackgroundService();

  Future<void> initialize() async {
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'ble_background_channel',
      'BLE Background Service',
      description: 'Keeps the smart band connected in the background',
      importance: Importance.low,
    );

    final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
        FlutterLocalNotificationsPlugin();

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    await _service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: onStart,
        autoStart: true,
        isForegroundMode: true,
        notificationChannelId: 'ble_background_channel',
        initialNotificationTitle: 'CCEP Smart Band',
        initialNotificationContent: 'Monitoring health data...',
        foregroundServiceNotificationId: 888,
      ),
      iosConfiguration: IosConfiguration(
        autoStart: true,
        onForeground: onStart,
      ),
    );
  }

  Future<void> start() async {
    await _service.startService();
  }
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();

  // Initialize Bluetooth Service in the background isolate
  final app_bluetooth.BleService bluetoothService = app_bluetooth.BleService();
  bool isConnected = false;

  // Attempt to initialize and auto-connect
  try {
    await bluetoothService.initialize();
    isConnected = bluetoothService.isConnected;
    
    // Listen for data and connection state in background
    bluetoothService.getConnectionStateStream().listen((connected) {
      isConnected = connected;
      if (service is AndroidServiceInstance) {
        service.setForegroundNotificationInfo(
          title: 'CCEP Smart Band',
          content: connected
              ? 'Band connected and monitoring...'
              : 'Searching for band...',
        );
      }
    });

    // We don't need to manually save here because BleService._processHealthData 
    // already calls _databaseService.saveHealthRecord(healthData)
    bluetoothService.healthDataStream.listen((data) {
      debugPrint('[Background] Received health data: $data');
    });

  } catch (e) {
    debugPrint('[Background] Bluetooth initialization failed: $e');
  }

  if (service is AndroidServiceInstance) {
    service.on('setAsForeground').listen((event) {
      service.setAsForegroundService();
    });

    service.on('setAsBackground').listen((event) {
      service.setAsBackgroundService();
    });
  }

  service.on('stopService').listen((event) {
    service.stopSelf();
  });

  service.on('updateStatus').listen((event) {
    if (event != null && event['connected'] != null) {
      isConnected = event['connected'] as bool;

      // Update notification immediately on status change
      if (service is AndroidServiceInstance) {
        service.setForegroundNotificationInfo(
          title: 'CCEP Smart Band',
          content: isConnected
              ? 'Band connected and monitoring...'
              : 'Waiting for band connection...',
        );
      }
    }
  });

  // Periodic check to ensure foreground notification is fresh and service is alive
  Timer.periodic(const Duration(seconds: 15), (timer) async {
    if (service is AndroidServiceInstance) {
      if (await service.isForegroundService()) {
        service.setForegroundNotificationInfo(
          title: 'CCEP Smart Band',
          content: isConnected
              ? 'Connected and monitoring...'
              : 'Searching for band...',
        );
      }
    }
    
    // If not connected, trigger an auto-connect check
    if (!isConnected) {
      bluetoothService.initialize(); // This will trigger _tryAutoConnectSavedDevice
    }
  });
}
