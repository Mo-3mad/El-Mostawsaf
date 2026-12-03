import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/bluetooth_service.dart' as app_bluetooth;
import '../core/services/mock_bluetooth_service.dart';
import '../core/services/database_service.dart';
import '../core/services/api_service.dart';
import '../models/health_record.dart';

class HealthProvider with ChangeNotifier, WidgetsBindingObserver {
  final app_bluetooth.BleService _bluetoothService = app_bluetooth.BleService();
  final MockBluetoothService _mockBluetoothService = MockBluetoothService();
  final DatabaseService _databaseService = DatabaseService();
  final ApiService _apiService = ApiService();

  bool _useRealBluetooth = true; // Try real Bluetooth first
  List<HealthRecord> _healthRecords = [];
  Map<String, dynamic> _currentHealthData = {};
  Map<String, dynamic> _testHealthData = {}; // Raw packets for manual tests
  List<String> _healthTips = [];
  bool _isLoading = false;
  bool _isBluetoothConnected = false;
  String? _error;
  StreamSubscription<Map<String, dynamic>>? _healthDataSubscription;
  Timer? _syncTimer;
  
  int _liveModeSubscribers = 0;
  Timer? _stopLiveTimer;

  // Getters
  List<HealthRecord> get healthRecords => _healthRecords;
  Map<String, dynamic> get currentHealthData => _currentHealthData;
  Map<String, dynamic> get testHealthData => _testHealthData;
  List<String> get healthTips => _healthTips;
  bool get isLoading => _isLoading;
  bool get isBluetoothConnected => _isBluetoothConnected;
  bool get isDeviceConnected => _isBluetoothConnected;
  String? get connectedDeviceName => _useRealBluetooth ? _bluetoothService.connectedDeviceName : 'جهاز محاكي';
  String? get error => _error;
  
  // Band Status getters
  int get bandStatus => _currentHealthData['status'] as int? ?? 0;

  HealthProvider() {
    WidgetsBinding.instance.addObserver(this);
    _initializeBluetooth();
    _loadHealthRecords();
    _loadHealthTips();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    debugPrint('[HealthProvider] App Lifecycle: $state');
    
    if (state == AppLifecycleState.resumed) {
      // App came back to foreground
      if (_liveModeSubscribers > 0 && _useRealBluetooth && _isBluetoothConnected) {
        debugPrint('[HealthProvider] Resuming Live Mode & Heartbeat for $_liveModeSubscribers subscribers');
        _bluetoothService.startLiveMode();
        _startHeartbeatTimer();
      }
    } else {
      // App went to background (paused, inactive, or detached)
      if (_useRealBluetooth && _isBluetoothConnected) {
        debugPrint('[HealthProvider] App in background, pausing Live Mode & Heartbeat to save battery');
        _bluetoothService.stopLiveMode();
        _heartbeatTimer?.cancel();
        _heartbeatTimer = null;
        sendSleepCommand(); // Explicitly tell the band to go to sleep
      }
    }
  }

  // Initialize Bluetooth connection
  void _initializeBluetooth() async {
    try {
      // Try to initialize real Bluetooth first
      final isInitialized = await _bluetoothService.initialize();
      if (isInitialized) {
        _useRealBluetooth = true;
        _isBluetoothConnected = _bluetoothService.isConnected;
        
        // Listen to dynamic connection state changes
        _bluetoothService.getConnectionStateStream().listen((isConnected) {
          _isBluetoothConnected = isConnected;
          
          // Update background service notification
          FlutterBackgroundService().invoke('updateStatus', {'connected': isConnected});
          
          notifyListeners();
        });

        _subscribeToHealthData();
        debugPrint('Using real Bluetooth service');
      } else {
        // Fall back to mock service
        _useRealBluetooth = false;
        await _mockBluetoothService.initialize();
        _isBluetoothConnected = _mockBluetoothService.isConnected;
        _subscribeToMockHealthData();
        debugPrint('Using mock Bluetooth service');
      }
    } catch (e) {
      // Fall back to mock service on error
      _useRealBluetooth = false;
      await _mockBluetoothService.initialize();
      _subscribeToMockHealthData();
      debugPrint('Bluetooth initialization failed, using mock service: $e');
    }
  }

  int _trendsVersion = 0;
  int get trendsVersion => _trendsVersion;

  // Subscribe to health data stream
  void _subscribeToHealthData() {
    _healthDataSubscription?.cancel();
    _healthDataSubscription = _bluetoothService.healthDataStream.listen(
      (data) {
        _testHealthData = data;
        
        // Merge incoming data with existing valid data to prevent zeroing out metrics
        // when the band is in a mode that doesn't measure all sensors (like Standby or specific HR mode)
        final incomingStatus = data['status'];
        if (incomingStatus == 100 || incomingStatus == 1 || incomingStatus == 2 || incomingStatus == 0x30 || incomingStatus == 0x31) {
          final updatedData = Map<String, dynamic>.from(_currentHealthData);
          final int hr = data['heartRate'] as int? ?? 0;
          if (hr > 0) updatedData['heartRate'] = hr;
          
          final int spo2 = data['oxygenSaturation'] as int? ?? 0;
          if (spo2 > 0) updatedData['oxygenSaturation'] = spo2;
          
          final double temp = (data['temperature'] as num?)?.toDouble() ?? 0.0;
          if (temp > 0.0) updatedData['temperature'] = temp;
          
          final int steps = data['steps'] as int? ?? 0;
          if (steps > 0) updatedData['steps'] = steps;
          
          final int sleep = data['sleepScore'] as int? ?? 0;
          if (sleep > 0) updatedData['sleepScore'] = sleep;
          
          if (data.containsKey('battery')) {
            updatedData['battery'] = data['battery'];
          }
          
          updatedData['status'] = incomingStatus;
          updatedData['timestamp'] = data['timestamp'];
          
          _currentHealthData = updatedData;
        }
        
        if (data['status'] == 100 || data['status'] == 1) _saveHealthRecord(data);
        notifyListeners();
      },
      onError: (error) {
        _setError('Bluetooth data error: $error');
      },
    );
    _startPeriodicSync();
  }

  // Subscribe to mock health data stream
  void _subscribeToMockHealthData() {
    _healthDataSubscription?.cancel();
    _healthDataSubscription = _mockBluetoothService.healthDataStream.listen(
      (data) {
        _testHealthData = data;
        
        // Merge mock data similarly
        final incomingStatus = data['status'];
        if (incomingStatus == 100 || incomingStatus == 1 || incomingStatus == 2 || incomingStatus == 0x30 || incomingStatus == 0x31) {
          final updatedData = Map<String, dynamic>.from(_currentHealthData);
          final int hr = data['heartRate'] as int? ?? 0;
          if (hr > 0) updatedData['heartRate'] = hr;
          
          final int spo2 = data['oxygenSaturation'] as int? ?? 0;
          if (spo2 > 0) updatedData['oxygenSaturation'] = spo2;
          
          final double temp = (data['temperature'] as num?)?.toDouble() ?? 0.0;
          if (temp > 0.0) updatedData['temperature'] = temp;
          
          final int steps = data['steps'] as int? ?? 0;
          if (steps > 0) updatedData['steps'] = steps;
          
          final int sleep = data['sleepScore'] as int? ?? 0;
          if (sleep > 0) updatedData['sleepScore'] = sleep;
          
          if (data.containsKey('battery')) {
            updatedData['battery'] = data['battery'];
          }
          
          updatedData['status'] = incomingStatus;
          updatedData['timestamp'] = data['timestamp'];
          
          _currentHealthData = updatedData;
        }

        if (data['status'] == 100 || data['status'] == 1) _saveHealthRecord(data);
        notifyListeners();
      },
      onError: (error) {
        _setError('Bluetooth data error: $error');
      },
    );
    _startPeriodicSync();
  }

  void _startPeriodicSync() {
    _syncTimer?.cancel();
    // Check every 15 minutes if it's time to sync the 8-hour batch
    _syncTimer = Timer.periodic(const Duration(minutes: 15), (timer) async {
      await _checkAndSyncWearableData();
    });
    // Also trigger a check immediately on initialization
    Future.delayed(const Duration(seconds: 10), () {
      _checkAndSyncWearableData();
    });
  }

  Future<void> _checkAndSyncWearableData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastSyncStr = prefs.getString('last_wearable_sync_time');
      final now = DateTime.now();
      
      if (lastSyncStr != null) {
        final lastSync = DateTime.tryParse(lastSyncStr);
        if (lastSync != null && now.difference(lastSync).inHours < 8) {
          debugPrint('[HealthProvider] Skipping periodic sync: last sync was at $lastSync (less than 8 hours ago)');
          return;
        }
      }
      
      final sessionId = prefs.getString('current_user_id');
      if (sessionId == null) return;

      // Grab the last 8 hours of records
      final eightHoursAgo = now.subtract(const Duration(hours: 8));
      final targetRecords = _healthRecords.where((record) {
        return record.timestamp.isAfter(eightHoursAgo);
      }).toList();

      final List<int> heartRates = targetRecords.map((r) => r.heartRate).whereType<int>().where((v) => v >= 35 && v <= 220).toList();
      final List<int> spo2List = targetRecords.map((r) => r.oxygenSaturation).whereType<int>().where((v) => v >= 60 && v <= 100).toList();
      final List<double> temperatures = targetRecords.map((r) => r.temperature).whereType<double>().where((v) => v >= 28.0 && v <= 45.0).toList();
      final List<int> stepsList = targetRecords.map((r) => r.steps).whereType<int>().toList();
      final List<int> sleepScores = targetRecords.map((r) => r.sleepScore).whereType<int>().where((v) => v > 0).toList();

      // Skip sync if we don't have sufficient vital data to avoid 400 Bad Requests
      if (heartRates.isEmpty || spo2List.isEmpty || temperatures.isEmpty) {
        debugPrint('[HealthProvider] Skipping periodic sync: Insufficient data in last 8 hours (HR: ${heartRates.length}, SpO2: ${spo2List.length}, Temp: ${temperatures.length})');
        return;
      }

      final payload = {
        'session_id': sessionId,
        'heart_rates': heartRates,
        'spo2_list': spo2List,
        'temperatures': temperatures,
        'steps_list': stepsList,
        'sleep_scores': sleepScores,
      };

      final batchSent = await _apiService.sendWearableDataBatch(payload);
      if (batchSent) {
        await prefs.setString('last_wearable_sync_time', now.toIso8601String());
        debugPrint('[HealthProvider] Successfully streamed 8-hour periodic background payload to /api/wearable/data/batch');
      } else {
        debugPrint('[HealthProvider] Periodic sync failed (batch upload rejected)');
      }
    } catch (e) {
      debugPrint('[HealthProvider] Periodic sync failed: $e');
    }
  }

  // Load health records from database
  Future<void> _loadHealthRecords() async {
    try {
      _setLoading(true);
      _databaseService.getHealthRecords(limit: 10000).listen((records) {
        _healthRecords =
            records.map((data) => HealthRecord.fromMap(data)).toList();
            
        // Pre-fill live health data with the latest non-zero valid record so UI doesn't say "Waiting for first packet"
        if (_currentHealthData.isEmpty && _healthRecords.isNotEmpty) {
          _currentHealthData = getLastValidHealthData();
          _currentHealthData['battery'] = 100; // Placeholder for cached battery
        }
        notifyListeners();
      });
    } catch (e) {
      _setError('Failed to load health records: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Load health tips from AI
  Future<void> _loadHealthTips() async {
    try {
      _healthTips = await _apiService.getHealthTips();
      notifyListeners();
    } catch (e) {
      _healthTips = [
        'Stay hydrated by drinking 8 glasses of water daily',
        'Take regular breaks from screens to rest your eyes',
        'Get at least 7-8 hours of quality sleep each night',
      ];
      notifyListeners();
    }
  }

  // Save health record to database
  Future<void> _saveHealthRecord(Map<String, dynamic> data) async {
    try {
      final recordMap = {
        ...data,
        'userId': _databaseService.currentUserId,
      };
      
      // Update local list for immediate UI feedback in trends
      _healthRecords.insert(0, HealthRecord.fromMap(recordMap));
      if (_healthRecords.length > 10000) _healthRecords.removeLast();
      
      _cachedTrends = null; // Clear cache on new data
      _trendsVersion++; // Increment version to trigger UI updates
      notifyListeners();
      
    } catch (e) {
      debugPrint('[HealthProvider] Error saving record: $e');
    }
  }

  // Scan for Bluetooth devices
  Future<List<dynamic>> scanForDevices() async {
    try {
      _setLoading(true);
      _clearError();

      if (_useRealBluetooth) {
        // Use real Bluetooth service
        final List<ScanResult> devices =
            await _bluetoothService.scanForDevices();
        return devices;
      } else {
        // Use mock service
        final devices = await _mockBluetoothService.scanForDevices();
        return devices;
      }
    } catch (e) {
      _setError('Failed to scan for devices: $e');
      // Fall back to mock if real Bluetooth fails
      if (_useRealBluetooth) {
        _useRealBluetooth = false;
        return await _mockBluetoothService.scanForDevices();
      }
      return [];
    } finally {
      _setLoading(false);
    }
  }

  // Connect to Bluetooth device
  Future<bool> connectToDevice(dynamic device) async {
    try {
      _setLoading(true);
      _clearError();

      bool isConnected = false;

      if (_useRealBluetooth) {
        // Connect using real Bluetooth
        if (device is ScanResult) {
          final name = device.device.platformName.isNotEmpty
              ? device.device.platformName
              : device.advertisementData.advName.isNotEmpty
                  ? device.advertisementData.advName
                  : device.device.remoteId.str;
          isConnected = await _bluetoothService.connectToDevice(device.device, deviceName: name);
        } else {
          _setError('Invalid device type for real Bluetooth');
          return false;
        }

        if (isConnected) {
          _subscribeToHealthData();
          // Force band into Standby mode upon connection to prevent automatic live streaming
          // This ensures the app defaults to cached data on restart
          updateBandMode(0x30);
        }
      } else {
        // Connect using mock service
        isConnected = await _mockBluetoothService.connectToDevice(device);
        if (isConnected) {
          _subscribeToMockHealthData();
          updateBandMode(0x30);
        }
      }

      _isBluetoothConnected = isConnected;
      return isConnected;
    } catch (e) {
      _setError('Failed to connect to device: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Disconnect from Bluetooth device
  Future<void> disconnectDevice() async {
    try {
      if (_useRealBluetooth) {
        await _bluetoothService.disconnect();
        // Stop background service on explicit disconnect
        FlutterBackgroundService().invoke('stopService');
      } else {
        await _mockBluetoothService.disconnect();
      }
      _isBluetoothConnected = false;
      _currentHealthData = {};
      notifyListeners();
    } catch (e) {
      _setError('Failed to disconnect device: $e');
    }
  }


  // Analyze current health data with AI
  Future<String> analyzeHealthData() async {
    try {
      _setLoading(true);
      _clearError();

      final analysis = await _apiService.analyzeHealthData(_currentHealthData);
      return analysis;
    } catch (e) {
      _setError('Failed to analyze health data: $e');
      return 'Unable to analyze health data at this time.';
    } finally {
      _setLoading(false);
    }
  }

  // Get health records by date range
  List<HealthRecord> getHealthRecordsByDateRange(DateTime start, DateTime end) {
    final filtered = _healthRecords.where((record) {
      return record.timestamp.isAfter(start) && record.timestamp.isBefore(end);
    }).toList();
    
    // Return in chronological order (oldest to newest) for chart display
    return filtered.reversed.toList();
  }

  // Get latest health record
  HealthRecord? get latestHealthRecord {
    if (_healthRecords.isEmpty) return null;
    return _healthRecords.first;
  }

  // Get health statistics
  Map<String, dynamic> getHealthStatistics() {
    if (_healthRecords.isEmpty) {
      return {
        'averageHeartRate': 0,
        'averageSteps': 0,
        'totalRecords': 0,
        'healthScore': 0,
      };
    }

    final heartRates = _healthRecords
        .where((record) => record.heartRate != null)
        .map((record) => record.heartRate!)
        .toList();

    final steps = _healthRecords
        .where((record) => record.steps != null)
        .map((record) => record.steps!)
        .toList();

    final averageHeartRate = heartRates.isNotEmpty
        ? heartRates.reduce((a, b) => a + b) / heartRates.length
        : 0.0;

    final averageSteps =
        steps.isNotEmpty ? steps.reduce((a, b) => a + b) / steps.length : 0.0;

    final healthScores =
        _healthRecords.map((record) => record.getHealthScore()).toList();

    final averageHealthScore = healthScores.isNotEmpty
        ? healthScores.reduce((a, b) => a + b) / healthScores.length
        : 0.0;

    return {
      'averageHeartRate': averageHeartRate.round(),
      'averageSteps': averageSteps.round(),
      'totalRecords': _healthRecords.length,
      'healthScore': averageHealthScore.round(),
    };
  }

  Map<String, List<HealthRecord>>? _cachedTrends;
  DateTime? _lastTrendCalculation;

  // Get health trends (daily, weekly, monthly)
  Map<String, List<HealthRecord>> getHealthTrends() {
    final now = DateTime.now();
    
    // Use cache if it's less than 30 seconds old
    if (_cachedTrends != null && 
        _lastTrendCalculation != null && 
        now.difference(_lastTrendCalculation!).inSeconds < 30) {
      return _cachedTrends!;
    }

    // Daily trends (starting from 00:00 today)
    final dailyStart = DateTime(now.year, now.month, now.day);
    final dailyRecords = getHealthRecordsByDateRange(dailyStart, now);
    
    // Weekly trends (last 7 days)
    final weeklyStart = now.subtract(const Duration(days: 7));
    final weeklyRecords = getHealthRecordsByDateRange(weeklyStart, now);
    
    // Monthly trends (starting from the 1st of current month)
    final monthlyStart = DateTime(now.year, now.month, 1);
    final monthlyRecords = getHealthRecordsByDateRange(monthlyStart, now);
    
    _cachedTrends = {
      'daily': dailyRecords,
      'weekly': weeklyRecords,
      'monthly': monthlyRecords,
    };
    _lastTrendCalculation = now;
    _trendsVersion++;
    
    return _cachedTrends!;
  }

  // Refresh health data
  Future<void> refreshHealthData() async {
    await _loadHealthRecords();
    await _loadHealthTips();
  }

  // Sync health data (placeholder method)
  Future<void> syncHealthData() async {
    // In a real implementation, this would sync data from connected device
    // For now, we'll just trigger a refresh of health data
    await refreshHealthData();
  }

  // Set loading state
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  // Set error message
  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  // Clear error message
  void _clearError() {
    _error = null;
    notifyListeners();
  }

  // Clear error manually
  void clearError() {
    _clearError();
  }

  // ==================== Live Mode Controls ====================
  
  Timer? _heartbeatTimer;

  void _startHeartbeatTimer() {
    _heartbeatTimer?.cancel();
    // Initial beat
    sendHeartbeat();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      sendHeartbeat();
    });
    debugPrint('[HealthProvider] Central Heartbeat started');
  }

  void _stopHeartbeatTimer() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    sendSleepCommand();
    debugPrint('[HealthProvider] Central Heartbeat stopped');
  }

  void startLiveMonitoring() {
    _stopLiveTimer?.cancel();
    _liveModeSubscribers++;
    debugPrint('[HealthProvider] Live screens active: $_liveModeSubscribers');
    if (_liveModeSubscribers == 1 && _useRealBluetooth) {
      _bluetoothService.startLiveMode();
      _startHeartbeatTimer();
    }
  }
  
  void stopLiveMonitoring() {
    if (_liveModeSubscribers > 0) {
      _liveModeSubscribers--;
    }
    debugPrint('[HealthProvider] Live screens active: $_liveModeSubscribers');
    
    _stopLiveTimer?.cancel();
    if (_liveModeSubscribers == 0 && _useRealBluetooth) {
      // Add a small delay to allow screen transitions to startLiveMonitoring before killing the band
      _stopLiveTimer = Timer(const Duration(milliseconds: 500), () {
        if (_liveModeSubscribers == 0) {
          _bluetoothService.stopLiveMode();
          _stopHeartbeatTimer();
        }
      });
    }
  }

  /// Commands the ESP32 to enter a specific power mode depending on the active screen.
  void setScreenMode(int mode) {
    if (_useRealBluetooth && _isBluetoothConnected) {
      _bluetoothService.updateActiveLiveMode(mode);
    }
  }

  /// Sends a single keep-alive byte [49] = ASCII '1' to the ESP32 control characteristic.
  /// Call this from a periodic screen-level timer every 4 seconds.
  void sendHeartbeat() {
    if (_useRealBluetooth && _currentBandMode == 0x31) {
      _bluetoothService.sendRawCommand(49); // 0x31 = '1'
    }
  }



  /// Sends the sleep byte [48] = ASCII '0' to shut the MAX sensor off immediately.
  /// Call this from screen dispose() before cancelling the timer.
  Future<void> sendSleepCommand() async {
    if (_useRealBluetooth) {
      await _bluetoothService.sendRawCommandAsync(48); // 0x30 = '0'
    }
  }

  int _currentBandMode = 0x30;
  int get currentBandMode => _currentBandMode;
  
  int _userPreferredMode = 0x30; // Remembers if user wants Standby (0x30) or Live (0x31)
  int get userPreferredMode => _userPreferredMode;

  void setUserPreferredMode(int mode) {
    _userPreferredMode = mode;
    notifyListeners();
  }
  
  List<dynamic> _aiAnalyses = [];
  List<dynamic> get aiAnalyses => _aiAnalyses;

  void updateBandMode(int mode) {
    _currentBandMode = mode;
    setScreenMode(mode); // Ensure the background watchdog stops overriding it!
    sendRawCommand(mode);
    notifyListeners();
  }

  void sendRawCommand(int command) {
    if (_useRealBluetooth) {
      _bluetoothService.sendRawCommand(command);
    }
  }

  Map<String, dynamic> getLastValidHealthData() {
    final Map<String, dynamic> validData = {};
    for (var record in _healthRecords) {
      if (validData['heartRate'] == null && record.heartRate != null && record.heartRate! > 0) {
        validData['heartRate'] = record.heartRate;
      }
      if (validData['oxygenSaturation'] == null && record.oxygenSaturation != null && record.oxygenSaturation! > 0) {
        validData['oxygenSaturation'] = record.oxygenSaturation;
      }
      if (validData['temperature'] == null && record.temperature != null && record.temperature! > 0.0) {
        validData['temperature'] = record.temperature;
      }
      if (validData['steps'] == null && record.steps != null && record.steps! > 0) {
        validData['steps'] = record.steps;
      }
      if (validData['sleepScore'] == null && record.sleepScore != null && record.sleepScore! > 0) {
        validData['sleepScore'] = record.sleepScore;
      }
      if (validData.length >= 5) break;
    }
    
    // Fallback to the absolute latest record if some fields are still missing
    if (_healthRecords.isNotEmpty) {
      final latest = _healthRecords.first.toMap();
      validData['heartRate'] ??= latest['heartRate'];
      validData['oxygenSaturation'] ??= latest['oxygenSaturation'];
      validData['temperature'] ??= latest['temperature'];
      validData['steps'] ??= latest['steps'];
      validData['sleepScore'] ??= latest['sleepScore'];
      validData['status'] = 100; // indicating cached data
    }
    
    return validData;
  }

  Future<void> saveManualMeasurement({int? heartRate, int? oxygenSaturation, double? temperature}) async {
    final Map<String, dynamic> data = {
      'timestamp': DateTime.now().toIso8601String(),
    };
    if (heartRate != null) data['heartRate'] = heartRate;
    if (oxygenSaturation != null) data['oxygenSaturation'] = oxygenSaturation;
    if (temperature != null) data['temperature'] = temperature;
    
    await _saveHealthRecord(data);
  }

  Future<void> fetchAiAnalyses() async {
    try {
      final reports = await _apiService.getAiReports();
      _aiAnalyses = reports.where((report) {
        final type = report['analysis_type'];
        return type == 'vital_signs_analysis' || type == 'wearable_analysis';
      }).toList();
      notifyListeners();
    } catch (e) {
      debugPrint('[HealthProvider] Error fetching AI analyses: $e');
    }
  }

  // Trigger AI Analysis
  Future<void> triggerAiAnalysis() async {
    if (_isLoading) return;
    try {
      _setLoading(true);
      final prefs = await SharedPreferences.getInstance();
      final sessionId = prefs.getString('current_user_id');
      
      if (sessionId == null) {
        _setError('User not found. Please log in again.');
        _setLoading(false);
        return;
      }

      _setError('Triggering AI Analysis...');
      
      // Grab the last 8 hours of records (approx 96 records)
      final now = DateTime.now();
      final eightHoursAgo = now.subtract(const Duration(hours: 8));
      var targetRecords = _healthRecords.where((record) {
        return record.timestamp.isAfter(eightHoursAgo);
      }).toList();

      if (targetRecords.isEmpty) {
        targetRecords = _healthRecords.take(96).toList();
      }
      
      if (targetRecords.isEmpty) {
        _setError('No local data to analyze. Please ensure your device is recording vitals. / لا توجد قراءات حيوية محلية للتحليل.');
        _setLoading(false);
        return;
      }
      
      final List<int> heartRates = targetRecords.map((r) => r.heartRate).whereType<int>().where((v) => v >= 35 && v <= 220).toList();
      final List<int> spo2List = targetRecords.map((r) => r.oxygenSaturation).whereType<int>().where((v) => v >= 60 && v <= 100).toList();
      final List<double> temperatures = targetRecords.map((r) => r.temperature).whereType<double>().where((v) => v >= 28.0 && v <= 45.0).toList();
      final List<int> stepsList = targetRecords.map((r) => r.steps).whereType<int>().toList();
      final List<int> sleepScores = targetRecords.map((r) => r.sleepScore).whereType<int>().where((v) => v > 0).toList();

      if (heartRates.isEmpty || spo2List.isEmpty || temperatures.isEmpty) {
        _setError('No sufficient local data in the last 8 hours to analyze. Please ensure your device has recorded heart rate, SpO2, and temperature. / لا توجد قراءات حيوية كافية في آخر 8 ساعات لتحليلها.');
        _setLoading(false);
        return;
      }

      // Await the upload and trigger process so the loading state matches the request cycle
      await _uploadDataAndTriggerAi(sessionId, heartRates, spo2List, temperatures, stepsList, sleepScores);
      _setLoading(false);
    } catch (e) {
      _setError('Failed to start analysis: $e');
      _setLoading(false);
    }
  }

  Future<void> _uploadDataAndTriggerAi(
    String sessionId,
    List<int> heartRates,
    List<int> spo2List,
    List<double> temperatures,
    List<int> stepsList,
    List<int> sleepScores,
  ) async {
    try {
      debugPrint('[HealthProvider] Sending wearable data batch for session: $sessionId');

      final batchPayload = {
        'session_id': sessionId,
        'heart_rates': heartRates,
        'spo2_list': spo2List,
        'temperatures': temperatures,
        'steps_list': stepsList,
        'sleep_scores': sleepScores,
      };

      // 1. Send cached data in batch
      final batchSent = await _apiService.sendWearableDataBatch(batchPayload);
      if (!batchSent) {
        debugPrint('[HealthProvider] Warning: Batch upload returned false/timeout. Waiting 5s for cold start container...');
        await Future.delayed(const Duration(seconds: 5));
      }

      // 2. Fetch the analysis (with retry loop for cold starts)
      debugPrint('[HealthProvider] Fetching daily wearable analysis for session: $sessionId');
      Map<String, dynamic>? analysisResponse;
      int retries = 3;
      while (retries > 0) {
        analysisResponse = await _apiService.getWearableDailyAnalysis(sessionId);
        if (analysisResponse != null) {
          break;
        }
        retries--;
        if (retries > 0) {
          debugPrint('[HealthProvider] Cold start or pending analysis. Retrying in 4 seconds... ($retries retries left)');
          await Future.delayed(const Duration(seconds: 4));
        }
      }
      
      if (analysisResponse != null) {
        // 3. Create history for this analysis in ai_medical_analysis (insert into backend DB)
        final summaryText = analysisResponse['summary_ar'] ?? analysisResponse['clinical_summary'] ?? analysisResponse['summary'] ?? 'Wearable Vitals Analysis';
        final recsText = analysisResponse['recommendations'] ?? '';
        final riskLevelText = analysisResponse['risk_level'] ?? 'low';

        final reportData = {
          'analysis_type': 'vital_signs_analysis',
          'summary': summaryText,
          'details': {
            'heart_rates_count': heartRates.length,
            'spo2_count': spo2List.length,
            'temperatures_count': temperatures.length,
          },
          'recommendations': recsText,
          'risk_level': riskLevelText,
          'confidence_score': 0.95,
          'model_name': 'Wearable AI Model',
          'status': 'reviewed'
        };

        await _apiService.createAiReport(reportData);
        
        await fetchAiAnalyses();
        _setError('AI Analysis completed successfully!');
        notifyListeners();
      } else {
        _setError('Failed to retrieve daily wearable analysis.');
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[HealthProvider] Error triggering AI: $e');
      _setError('Error triggering AI data: $e');
      notifyListeners();
    }
  }

  void clear() {
    _healthRecords = [];
    _currentHealthData = {};
    _trendsVersion++;
    _cachedTrends = null;
    disconnectDevice();
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _healthDataSubscription?.cancel();
    _syncTimer?.cancel();
    stopLiveMonitoring();
    _bluetoothService.dispose();
    _mockBluetoothService.dispose();
    super.dispose();
  }
}
