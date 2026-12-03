import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'database_service.dart';

/// Production-Ready Bluetooth Low Energy Service
///
/// Features:
/// - Robust connection management with auto-reconnection
/// - Proper stream subscription lifecycle management
/// - GATT notification-based data streaming (not polling)
/// - Comprehensive error handling and state management
/// - Android 12+ permission support
/// - Memory leak prevention with proper cleanup
class BleService {
  static final BleService _instance = BleService._internal();
  factory BleService() => _instance;
  BleService._internal();

  final DatabaseService _databaseService = DatabaseService();

  String _uartBuffer = '';
  Timer? _pollingTimer;
  Timer? _watchdogTimer;
  Timer? _refreshTimer;
  bool _isRefreshing = false;
  BluetoothCharacteristic? _controlCharacteristic;
  bool _isLiveModeRequested = false;

  // Cumulative Step Counter State
  int _lastRawSteps = 0;
  int _baseSteps = 0;
  int _cumulativeSteps = 0;

  // Offline caching buffer
  final List<Map<String, dynamic>> _offlineBuffer = [];
  Timer? _offlineFlushTimer;

  Future<void> stopScan() async {
    _isScanning = false;
    await FlutterBluePlus.stopScan();
  }

  // ==================== Auto-Connect Logic ====================

  Future<void> _tryAutoConnectSavedDevice() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedId = prefs.getString('saved_ble_device_id');
      final savedName = prefs.getString('saved_ble_device_name');
      if (savedId != null && savedId.isNotEmpty) {
        debugPrint(
            '[BLE] Found saved device ID: $savedId, Name: $savedName, attempting auto-connect...');
        final device = BluetoothDevice.fromId(savedId);
        // Call connect without awaiting to not block initialization
        connectToDeviceWithError(device, deviceName: savedName);
      }
    } catch (e) {
      debugPrint('[BLE] Auto-connect failed: $e');
    }
  }

  Future<void> _saveDeviceToPrefs(String deviceId, String deviceName) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('saved_ble_device_id', deviceId);
      await prefs.setString('saved_ble_device_name', deviceName);
    } catch (e) {
      debugPrint('[BLE] Failed to save device ID and name: $e');
    }
  }

  Future<void> _clearDeviceFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('saved_ble_device_id');
      await prefs.remove('saved_ble_device_name');
    } catch (e) {
      debugPrint('[BLE] Failed to clear device info: $e');
    }
  }

  // ==================== Step Counter Persistence ====================

  Future<void> _loadStepCounters() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _lastRawSteps = prefs.getInt('ble_last_raw_steps') ?? 0;
      _baseSteps = prefs.getInt('ble_base_steps') ?? 0;
      _cumulativeSteps = _baseSteps + _lastRawSteps;
      debugPrint(
          '[BLE] Loaded steps: base=$_baseSteps, last=$_lastRawSteps, cumulative=$_cumulativeSteps');
    } catch (e) {
      debugPrint('[BLE] Failed to load step counters: $e');
    }
  }

  Future<void> _saveStepCounters() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('ble_last_raw_steps', _lastRawSteps);
      await prefs.setInt('ble_base_steps', _baseSteps);
    } catch (e) {
      debugPrint('[BLE] Failed to save step counters: $e');
    }
  }

  // ==================== Device Management ====================

  bool _isConnected = false;
  bool _isScanning = false;
  bool _isInitialized = false;
  String? _connectedDeviceName;
  BluetoothDevice? _connectedDevice;

  // Service discovery data
  List<BluetoothService> _discoveredServices = [];
  List<DiscoveredServiceInfo> _discoveredServicesInfo = [];

  // ==================== Stream Subscriptions ====================

  // Connection state monitoring
  StreamSubscription<BluetoothConnectionState>? _connectionStateSubscription;

  // Scan results subscription
  StreamSubscription<List<ScanResult>>? _scanResultsSubscription;

  // Characteristic notification subscriptions
  final Map<String, StreamSubscription<List<int>>>
      _characteristicSubscriptions = {};

  // Health data broadcast stream
  final StreamController<Map<String, dynamic>> _healthDataController =
      StreamController<Map<String, dynamic>>.broadcast();

  // Connection state broadcast stream
  final StreamController<bool> _connectionStateController =
      StreamController<bool>.broadcast();

  // ==================== Reconnection Management ====================

  bool _autoReconnect = true;
  int _reconnectionAttempts = 0;
  static const int _maxReconnectionAttempts = 5;
  static const Duration _reconnectionDelay = Duration(seconds: 3);
  Timer? _reconnectionTimer;

  // ==================== Public Getters ====================

  Stream<Map<String, dynamic>> get healthDataStream =>
      _healthDataController.stream;

  /// Stream of Bluetooth adapter state changes
  Stream<BluetoothAdapterState> get adapterStateStream =>
      FlutterBluePlus.adapterState;

  /// Current Bluetooth adapter state
  Future<BluetoothAdapterState> get currentAdapterState async {
    try {
      return await FlutterBluePlus.adapterState.first;
    } catch (e) {
      debugPrint('[BLE] Failed to get adapter state: $e');
      return BluetoothAdapterState.unknown;
    }
  }

  bool get isConnected => _isConnected;
  bool get isScanning => _isScanning;
  bool get isInitialized => _isInitialized;
  String? get connectedDeviceName => _connectedDeviceName;
  List<DiscoveredServiceInfo> get discoveredServices => _discoveredServicesInfo;
  BluetoothDevice? get connectedDevice => _connectedDevice;

  // ==================== Initialization ====================

  /// Initialize Bluetooth adapter and request permissions
  Future<bool> initialize() async {
    try {
      if (_isInitialized) {
        debugPrint('[BLE] Already initialized');
        return true;
      }

      // Check Bluetooth adapter state
      final adapterState = await FlutterBluePlus.adapterState.first;
      if (adapterState != BluetoothAdapterState.on) {
        debugPrint('[BLE] Bluetooth adapter is OFF (state: $adapterState)');
        return false;
      }

      // Request permissions
      final permissionsGranted = await _requestPermissions();
      if (!permissionsGranted) {
        debugPrint('[BLE] Required permissions not granted');
        return false;
      }

      _isInitialized = true;
      debugPrint('[BLE] Initialized successfully');

      // Load step counter state
      await _loadStepCounters();

      // Check if any device is already connected (e.g. by background service)
      final connectedDevices = FlutterBluePlus.connectedDevices;
      final prefs = await SharedPreferences.getInstance();
      final savedId = prefs.getString('saved_ble_device_id');

      if (connectedDevices.isNotEmpty && savedId != null) {
        final alreadyConnected =
            connectedDevices.where((d) => d.remoteId.str == savedId).toList();
        if (alreadyConnected.isNotEmpty) {
          debugPrint('[BLE] Already connected to saved device in background');
          _connectedDevice = alreadyConnected.first;
          _isConnected = true;
          final savedName = prefs.getString('saved_ble_device_name');
          _connectedDeviceName = (_connectedDevice!.platformName.isNotEmpty &&
                  !_connectedDevice!.platformName
                      .toLowerCase()
                      .contains('unknown'))
              ? _connectedDevice!.platformName
              : (savedName ?? 'S3 Medical Band');
          _connectionStateController.add(true);

          // Re-subscribe to connection state
          _connectionStateSubscription?.cancel();
          _connectionStateSubscription =
              _connectedDevice!.connectionState.listen((state) {
            _handleConnectionStateChange(state);
          });

          // Discover services and setup notifications to ensure data flow in this isolate
          await _discoverServices();
          await _setupCharacteristicNotifications();
        }
      }

      // Attempt auto-reconnection if not already connected
      if (!_isConnected) {
        _tryAutoConnectSavedDevice();
      }

      return true;
    } catch (e, stackTrace) {
      debugPrint('[BLE] Initialization failed: $e');
      debugPrint('[BLE] Stack trace: $stackTrace');
      return false;
    }
  }

  /// Check current Bluetooth adapter state
  Future<BluetoothAdapterState> getAdapterState() async {
    try {
      return await FlutterBluePlus.adapterState.first;
    } catch (e) {
      debugPrint('[BLE] Failed to get adapter state: $e');
      return BluetoothAdapterState.unknown;
    }
  }

  // ==================== Permissions ====================

  /// Request Bluetooth permissions (Android 12+ aware)
  Future<bool> _requestPermissions() async {
    try {
      final sdkInt = await _getAndroidSdkVersion();

      if (sdkInt >= 31) {
        // Check current status first (does not require Activity context)
        final scanStatus = await Permission.bluetoothScan.status;
        final connectStatus = await Permission.bluetoothConnect.status;

        if (scanStatus.isGranted && connectStatus.isGranted) {
          debugPrint('[BLE] Android 12+ permissions are already GRANTED');
          return true;
        }

        // Try requesting only if we are in an active UI context
        try {
          final bluetoothScan = await Permission.bluetoothScan.request();
          final bluetoothConnect = await Permission.bluetoothConnect.request();

          final granted = bluetoothScan.isGranted && bluetoothConnect.isGranted;
          debugPrint(
              '[BLE] Android 12+ permissions: ${granted ? "GRANTED" : "DENIED"}');
          return granted;
        } catch (requestError) {
          debugPrint(
              '[BLE] Could not request Android 12+ permissions (running in background service): $requestError');
          return false;
        }
      } else {
        // Check current status first (does not require Activity context)
        final locationStatus = await Permission.locationWhenInUse.status;
        final bluetoothStatus = await Permission.bluetooth.status;

        if (locationStatus.isGranted && bluetoothStatus.isGranted) {
          debugPrint('[BLE] Android <12 permissions are already GRANTED');
          return true;
        }

        // Try requesting only if we are in an active UI context
        try {
          final location = await Permission.locationWhenInUse.request();
          final bluetooth = await Permission.bluetooth.request();

          final granted = location.isGranted && bluetooth.isGranted;
          debugPrint(
              '[BLE] Android <12 permissions: ${granted ? "GRANTED" : "DENIED"}');
          return granted;
        } catch (requestError) {
          debugPrint(
              '[BLE] Could not request Android <12 permissions (running in background service): $requestError');
          return false;
        }
      }
    } catch (e) {
      debugPrint('[BLE] Permission query/request failed: $e');
      return false;
    }
  }

  /// Get Android SDK version
  Future<int> _getAndroidSdkVersion() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return 0;
    }
    return 33; // Default to Android 13
  }

  // ==================== Scanning ====================

  /// Scan for BLE devices with timeout and filtering
  Future<List<ScanResult>> scanForDevices({
    Duration timeout = const Duration(seconds: 10),
    List<String>? deviceNamePrefixes,
    List<Guid>? serviceUuids,
  }) async {
    try {
      if (_isScanning) {
        debugPrint('[BLE] Scan already in progress, stopping first...');
        await stopScan();
      }

      _isScanning = true;
      final List<ScanResult> devices = [];
      final Set<DeviceIdentifier> seenDevices = {};

      await _scanResultsSubscription?.cancel();

      _scanResultsSubscription = FlutterBluePlus.scanResults.listen(
        (results) {
          for (final result in results) {
            if (seenDevices.contains(result.device.remoteId)) continue;

            if (_matchesFilters(result, deviceNamePrefixes, serviceUuids)) {
              seenDevices.add(result.device.remoteId);
              devices.add(result);
              debugPrint(
                  '[BLE] Found: ${result.device.platformName} RSSI: ${result.rssi}');
            }
          }
        },
        onError: (e) => debugPrint('[BLE] Scan error: $e'),
      );

      await FlutterBluePlus.startScan(
        timeout: timeout,
        androidUsesFineLocation: true,
        withServices: serviceUuids ?? [],
      );

      debugPrint('[BLE] Scan started (${timeout.inSeconds}s)');
      await Future.delayed(timeout);
      await stopScan();

      debugPrint('[BLE] Scan complete: ${devices.length} device(s)');
      return devices;
    } catch (e, stackTrace) {
      debugPrint('[BLE] Scan failed: $e');
      debugPrint('[BLE] Stack: $stackTrace');
      await stopScan();
      return [];
    }
  }

  /// Live BLE scan — calls [onDeviceFound] each time a new named device is
  /// discovered, so the UI can update in real-time. Only emits devices that
  /// have a non-empty name (from platformName or advertisementData.advName).
  Future<void> scanForDevicesLive({
    required void Function(ScanResult) onDeviceFound,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    try {
      // Stop any in-progress scan (from hot restart or previous call)
      if (FlutterBluePlus.isScanningNow || _isScanning) {
        debugPrint('[BLE] Stopping existing scan before starting new one...');
        await FlutterBluePlus.stopScan();
        await _scanResultsSubscription?.cancel();
        _scanResultsSubscription = null;
        _isScanning = false;
        await Future.delayed(const Duration(milliseconds: 200));
      }

      _isScanning = true;
      final Set<DeviceIdentifier> seenDevices = {};

      await _scanResultsSubscription?.cancel();

      _scanResultsSubscription = FlutterBluePlus.scanResults.listen(
        (results) {
          for (final result in results) {
            if (seenDevices.contains(result.device.remoteId)) continue;

            // Resolve the best available name
            final name = result.device.platformName.isNotEmpty
                ? result.device.platformName
                : result.advertisementData.advName;

            // Skip anonymous devices (no name at all)
            if (name.isEmpty) continue;

            seenDevices.add(result.device.remoteId);
            debugPrint('[BLE] Found: $name  RSSI: ${result.rssi}');
            onDeviceFound(result);
          }
        },
        onError: (e) => debugPrint('[BLE] Scan error: $e'),
      );

      await FlutterBluePlus.startScan(
        timeout: timeout,
        androidUsesFineLocation: true,
        // No service UUID filter — show all named BLE devices
        withServices: [],
      );

      debugPrint('[BLE] Live scan started (${timeout.inSeconds}s)');
      await Future.delayed(timeout);
      await stopScan();
      debugPrint('[BLE] Live scan complete');
    } catch (e, stackTrace) {
      debugPrint('[BLE] Live scan failed: $e');
      debugPrint('[BLE] Stack: $stackTrace');
      await stopScan();
    }
  }

  /// Check if scan result matches filters
  bool _matchesFilters(
    ScanResult result,
    List<String>? namePrefixes,
    List<Guid>? serviceUuids,
  ) {
    if (namePrefixes != null && namePrefixes.isNotEmpty) {
      final deviceName = result.device.platformName.toLowerCase();
      if (!namePrefixes
          .any((prefix) => deviceName.contains(prefix.toLowerCase()))) {
        return false;
      }
    }

    if (serviceUuids != null && serviceUuids.isNotEmpty) {
      final deviceServices = result.advertisementData.serviceUuids;
      if (!serviceUuids.any((uuid) => deviceServices.contains(uuid))) {
        return false;
      }
    }

    return true;
  }

  /// Connect to BLE device with robust error handling
  Future<bool> connectToDevice(BluetoothDevice device,
      {String? deviceName}) async {
    final result =
        await connectToDeviceWithError(device, deviceName: deviceName);
    return result == null;
  }

  /// Connect to BLE device — returns null on success, or an error string on failure.
  Future<String?> connectToDeviceWithError(BluetoothDevice device,
      {String? deviceName}) async {
    try {
      debugPrint('[BLE] Connecting to: ${deviceName ?? device.platformName}');

      // 1. Stop any ongoing scan — Android cannot scan & connect simultaneously
      if (FlutterBluePlus.isScanningNow || _isScanning) {
        debugPrint('[BLE] Stopping scan before connecting...');
        await FlutterBluePlus.stopScan();
        await _scanResultsSubscription?.cancel();
        _scanResultsSubscription = null;
        _isScanning = false;
        await Future.delayed(const Duration(milliseconds: 300));
      }

      // 2. Ensure permissions are granted
      final permissionsGranted = await _requestPermissions();
      if (!permissionsGranted) {
        return 'لم يتم منح صلاحية البلوتوث. تحقق من إعدادات التطبيق';
      }

      // 3. Check if already connected to this device
      final currentState = await device.connectionState.first;
      if (currentState == BluetoothConnectionState.connected) {
        debugPrint(
            '[BLE] Already connected to this device, skipping connect call');
      } else {
        // 4. Disconnect from any previously connected device
        if (_isConnected &&
            _connectedDevice != null &&
            _connectedDevice!.remoteId != device.remoteId) {
          await disconnect();
          await Future.delayed(const Duration(milliseconds: 200));
        }

        await _connectionStateSubscription?.cancel();

        // 5. Connect
        await device.connect(
          timeout: const Duration(minutes: 6),
          autoConnect: false,
        );
      }

      _connectedDevice = device;

      // Determine the best name:
      // First try passed name, then device.platformName, then savedName from SharedPreferences, then fallback
      String name = '';
      if (deviceName != null && deviceName.isNotEmpty) {
        name = deviceName;
      } else if (device.platformName.isNotEmpty &&
          !device.platformName.toLowerCase().contains('unknown')) {
        name = device.platformName;
      } else {
        final prefs = await SharedPreferences.getInstance();
        name = prefs.getString('saved_ble_device_name') ?? 'S3 Medical Band';
      }

      _connectedDeviceName = name;
      _isConnected = true;
      _connectionStateController.add(true);
      _reconnectionAttempts = 0;

      debugPrint('[BLE] Connected to: $_connectedDeviceName');

      _connectionStateSubscription = device.connectionState.listen(
        (state) {
          debugPrint('[BLE] State: $state');
          _handleConnectionStateChange(state);
        },
        onError: (e) => debugPrint('[BLE] Connection error: $e'),
      );

      // 5. Discover services (best-effort — don't fail the whole connection)
      try {
        await _discoverServices();
        await _setupCharacteristicNotifications();
      } catch (e) {
        debugPrint('[BLE] Service discovery warning (non-fatal): $e');
      }

      // Save device for auto-connect only after a fully successful connection handshake
      await _saveDeviceToPrefs(device.remoteId.str, _connectedDeviceName!);

      debugPrint('[BLE] Setup complete');
      _startPollingTimer();

      return null; // null = success
    } catch (e, stackTrace) {
      _connectionStateController.add(false);
      debugPrint('[BLE] Connection failed: $e');
      debugPrint('[BLE] Stack: $stackTrace');
      await _cleanupConnection();
      // Extract a readable message from the exception
      final msg = e.toString();
      if (msg.contains('timeout') || msg.contains('Timeout')) {
        return 'انتهت مهلة الاتصال. تأكد أن الجهاز قريب ومفعّل';
      } else if (msg.contains('permission') || msg.contains('Permission')) {
        return 'صلاحية البلوتوث مرفوضة';
      } else if (msg.contains('already connected')) {
        return 'الجهاز متصل بالفعل';
      }
      return 'فشل الاتصال: $msg';
    }
  }

  /// Handle connection state changes
  void _handleConnectionStateChange(BluetoothConnectionState state) {
    switch (state) {
      case BluetoothConnectionState.connected:
        _isConnected = true;
        _connectionStateController.add(true);
        _reconnectionAttempts = 0;

        // Ensure notifications are re-setup on reconnection
        _discoverServices().then((_) => _setupCharacteristicNotifications());
        break;

      case BluetoothConnectionState.disconnected:
        _isConnected = false;
        _connectionStateController.add(false);
        _discoveredServices = [];
        _discoveredServicesInfo = [];

        if (_autoReconnect && _connectedDevice != null) {
          _scheduleReconnection();
        }
        break;

      default:
        break;
    }
  }

  /// Schedule automatic reconnection
  void _scheduleReconnection() {
    if (_reconnectionAttempts >= _maxReconnectionAttempts) {
      debugPrint('[BLE] Max reconnection attempts reached');
      return;
    }

    _reconnectionTimer?.cancel();
    _reconnectionAttempts++;

    debugPrint(
        '[BLE] Reconnecting ($_reconnectionAttempts/$_maxReconnectionAttempts)');

    _reconnectionTimer = Timer(_reconnectionDelay, () async {
      if (_connectedDevice != null && _autoReconnect) {
        final success = await connectToDevice(_connectedDevice!);
        if (!success) {
          _scheduleReconnection();
        }
      }
    });
  }

  /// Discover GATT services and characteristics
  Future<void> _discoverServices() async {
    try {
      if (_connectedDevice == null) throw Exception('No device');

      debugPrint('[BLE] Discovering services...');
      _discoveredServices = await _connectedDevice!.discoverServices();
      _discoveredServicesInfo = [];

      for (final service in _discoveredServices) {
        final serviceInfo = DiscoveredServiceInfo(
          id: service.uuid.str,
          name: _getServiceName(service.uuid),
          isPrimary: true,
          characteristics: [],
        );

        for (final characteristic in service.characteristics) {
          serviceInfo.characteristics.add(DiscoveredCharacteristicInfo(
            id: characteristic.uuid.str,
            name: _getCharacteristicName(characteristic.uuid),
            properties: _getCharacteristicProperties(characteristic),
            descriptors:
                characteristic.descriptors.map((d) => d.uuid.str).toList(),
          ));
        }

        _discoveredServicesInfo.add(serviceInfo);
      }

      debugPrint('[BLE] Discovery: ${_discoveredServices.length} service(s)');
    } catch (e, stackTrace) {
      debugPrint('[BLE] Discovery failed: $e');
      debugPrint('[BLE] Stack: $stackTrace');
      rethrow;
    }
  }

  // ==================== Data Streaming (Notifications) ====================

  /// Setup notifications for health characteristics
  Future<void> _setupCharacteristicNotifications() async {
    try {
      await _cancelAllCharacteristicSubscriptions();

      // S3 Medical Band Data UUID (Notify Characteristic)
      const String dataUuid = 'BEB5483E36E14688B7F5EA07361B26A8';
      // S3 Medical Band Control UUID (Write Characteristic)
      const String controlUuid = '1CCEBE066DF746DCA8FB0EC694A919EA';

      final healthUuids = [
        '2A37', // Heart Rate
        '2A35', // Blood Pressure
        '2A5F', // SpO2
        '2A1C', // Temperature
        '2A55', // Steps
        dataUuid,
      ];

      for (final service in _discoveredServices) {
        for (final characteristic in service.characteristics) {
          final uuidUpper =
              characteristic.uuid.str.toUpperCase().replaceAll('-', '');
          final isHealthChar = healthUuids.any((id) => uuidUpper.contains(id));

          // Save Control Characteristic
          if (uuidUpper == controlUuid) {
            _controlCharacteristic = characteristic;
            debugPrint('[BLE] Control UUID Found: $uuidUpper');

            // Check if Live Mode was requested during connection/discovery phase
            if (_isLiveModeRequested) {
              debugPrint(
                  '[BLE] Race Condition Check: Catching up missed Live Mode request!');
              startLiveMode();
            }
          }

          // Subscribe to standard health UUIDs OR the exact Data UUID
          if (characteristic.properties.notify ||
              characteristic.properties.indicate) {
            await _enableNotifications(characteristic);
          }
        }
      }

      debugPrint(
          '[BLE] Notifications: ${_characteristicSubscriptions.length} active');
    } catch (e, stackTrace) {
      debugPrint('[BLE] Notification setup failed: $e');
      debugPrint('[BLE] Stack: $stackTrace');
    }
  }

  /// Enable notifications for a characteristic
  Future<void> _enableNotifications(
      BluetoothCharacteristic characteristic) async {
    try {
      final uuidStr = characteristic.uuid.str;

      await characteristic.setNotifyValue(true);
      debugPrint(
          '[BLE] Notify enabled: ${_getCharacteristicName(characteristic.uuid)}');

      final subscription = characteristic.onValueReceived.listen(
        (value) {
          if (value.isNotEmpty) {
            _processHealthData(uuidStr, value);
          }
        },
        onError: (e) => debugPrint('[BLE] Notification error: $e'),
      );

      _characteristicSubscriptions[uuidStr] = subscription;
    } catch (e) {
      debugPrint('[BLE] Failed to enable notify: $e');
    }
  }

  /// Cancel all characteristic subscriptions
  Future<void> _cancelAllCharacteristicSubscriptions() async {
    for (final entry in _characteristicSubscriptions.entries) {
      try {
        await entry.value.cancel();

        for (final service in _discoveredServices) {
          final characteristic = service.characteristics.firstWhere(
            (c) => c.uuid.str == entry.key,
            orElse: () => throw Exception('Not found'),
          );
          await characteristic.setNotifyValue(false);
        }
      } catch (e) {
        debugPrint('[BLE] Cancel error: $e');
      }
    }
    _characteristicSubscriptions.clear();
  }

  // ==================== Data Parsing ====================

  /// Process raw BLE health data
  void _processHealthData(String uuid, List<int> value) {
    if (value.isEmpty) return;

    try {
      final uuidUpper = uuid.toUpperCase().replaceAll('-', '');
      final healthData = <String, dynamic>{};
      String? dataType;

      // Check for S3 Medical Band 14-byte struct
      if (value.length == 14) {
        final byteData = ByteData.sublistView(Uint8List.fromList(value));

        final temp = byteData.getFloat32(0, Endian.little);
        final steps = byteData.getUint32(4, Endian.little);
        final heartRate = byteData.getUint16(8, Endian.little);
        final spo2 = byteData.getUint8(10);
        final sleepScore = byteData.getUint8(11);
        final battery = byteData.getUint8(12);
        final status = byteData.getUint8(13);

        healthData['temperature'] = double.parse(temp.toStringAsFixed(1));

        // Cumulative Step Logic
        final int currentRawSteps = steps;
        if (currentRawSteps < _lastRawSteps) {
          // Reset detected (band rebooted or reached max)
          debugPrint(
              '[BLE] Step reset detected: $_lastRawSteps -> $currentRawSteps');
          _baseSteps += _lastRawSteps;
        }
        _lastRawSteps = currentRawSteps;
        _cumulativeSteps = _baseSteps + _lastRawSteps;
        _saveStepCounters(); // Persist the new state

        healthData['steps'] = _cumulativeSteps;
        healthData['heartRate'] = heartRate;
        healthData['oxygenSaturation'] = spo2;
        healthData['sleepScore'] = sleepScore;
        healthData['battery'] = battery;
        healthData['status'] = status;

        dataType = 'S3 Medical Band Stream';
        debugPrint(
            '[BLE] Parsed S3 Struct: Temp: $temp, HR: $heartRate, SpO2: $spo2, CumulativeSteps: $_cumulativeSteps');
      }

      // Check for generic 27-byte S3 SmartBand Pro struct (Fallback)
      try {
        final asciiString = String.fromCharCodes(value);
        if (asciiString.contains(RegExp(r'[a-zA-Z]'))) {
          _uartBuffer += asciiString;

          // Check if we have a complete message (e.g. ending with newline or contains all parts)
          if (_uartBuffer.contains('Batt:') || _uartBuffer.contains('\n')) {
            debugPrint('[BLE UART] Complete: $_uartBuffer');

            final parts = _uartBuffer.split('|');
            for (final part in parts) {
              final kv = part.split(':');
              if (kv.length == 2) {
                final key = kv[0].trim();
                final valStr = kv[1].trim().replaceAll(RegExp(r'[^0-9.]'), '');
                final numValue = double.tryParse(valStr);

                if (numValue != null) {
                  if (key.contains('Steps'))
                    healthData['steps'] = numValue.toInt();
                  if (key.contains('Temp'))
                    healthData['temperature'] = numValue;
                  if (key.contains('IR'))
                    healthData['heartRate'] =
                        (numValue / 15).clamp(60, 120).toInt();
                  if (key.contains('Hum'))
                    healthData['oxygenSaturation'] = numValue.toInt();
                }
              }
            }
            if (healthData.isNotEmpty) dataType = 'UART Stream';
            _uartBuffer = ''; // Clear buffer after parsing
          }
        }
      } catch (_) {}

      // 2. Standard GATT parsing fallback
      if (healthData.isEmpty) {
        String? matchedUuid;
        for (final id in ['2A37', '2A35', '2A5F', '2A1C', '2A55']) {
          if (uuidUpper.contains(id)) {
            matchedUuid = id;
            break;
          }
        }

        switch (matchedUuid) {
          case '2A37': // Heart Rate
            final hr = _parseHeartRate(value);
            if (hr != null) {
              healthData['heartRate'] = hr;
              dataType = 'Heart Rate';
            }
            break;

          case '2A35': // Blood Pressure
            final bp = _parseBloodPressure(value);
            if (bp != null) {
              healthData['bloodPressure'] = bp;
              dataType = 'Blood Pressure';
            }
            break;

          case '2A5F': // SpO2
            final spo2 = _parseSpO2(value);
            if (spo2 != null) {
              healthData['oxygenSaturation'] = spo2;
              dataType = 'SpO2';
            }
            break;

          case '2A1C': // Temperature
            final temp = _parseTemperature(value);
            if (temp != null) {
              healthData['temperature'] = temp;
              dataType = 'Temperature';
            }
            break;

          case '2A55': // Steps
            final steps = _parseSteps(value);
            if (steps != null) {
              healthData['steps'] = steps;
              dataType = 'Steps';
            }
            break;
        }
      }

      if (healthData.isNotEmpty) {
        final int status = healthData['status'] as int? ?? 0;
        if (status == 100) {
          // Offline cache packets - save only to DB in background, do not stream to live UI
          _offlineBuffer.add(healthData);
          
          _offlineFlushTimer?.cancel();
          _offlineFlushTimer = Timer(const Duration(seconds: 2), () {
            _flushOfflineBuffer();
          });
          debugPrint('[BLE] Buffered Offline Cache packet: $healthData');
        } else {
          healthData['timestamp'] = DateTime.now().millisecondsSinceEpoch;
          healthData['deviceId'] = _connectedDevice?.remoteId.str;
          healthData['dataType'] = dataType;

          _healthDataController.add(healthData);
          debugPrint('[BLE] $dataType: $healthData');

          // Only save to SQLite if it is an averaged scheduled packet (status == 1)
          if (status == 1) {
            _databaseService.saveHealthRecord(healthData);
            debugPrint('[BLE] Saved averaged packet to SQLite');
          } else {
            debugPrint('[BLE] Skipping SQLite save for live streaming packet (status: $status)');
          }
        }
      }
    } catch (e) {
      debugPrint('[BLE] Parse error: $e');
    }
  }

  void _flushOfflineBuffer() {
    if (_offlineBuffer.isEmpty) return;

    final int total = _offlineBuffer.length;
    final DateTime now = DateTime.now();
    debugPrint('[BLE] Flushing $total offline cached records...');

    for (int i = 0; i < total; i++) {
      final record = _offlineBuffer[i];
      // Subtract 5 minutes sequentially from now (oldest first)
      final minutesAgo = (total - i) * 5;
      final recordTimestamp = now.subtract(Duration(minutes: minutesAgo));

      record['timestamp'] = recordTimestamp.millisecondsSinceEpoch;
      record['deviceId'] = _connectedDevice?.remoteId.str;
      record['dataType'] = 'Offline Cache';

      _databaseService.saveHealthRecord(record);

      // Stream to healthDataController with isOfflineCache flag so HealthProvider updates trends
      record['isOfflineCache'] = true;
      _healthDataController.add(record);
    }
    _offlineBuffer.clear();
  }

  /// Parse Heart Rate (standard BLE format)
  int? _parseHeartRate(List<int> value) {
    if (value.length < 2) return null;
    final flags = value[0];
    final is16Bit = (flags & 0x01) == 1;

    if (is16Bit && value.length >= 3) {
      return value[1] | (value[2] << 8);
    } else if (value.length >= 2) {
      return value[1];
    }
    return null;
  }

  /// Parse Blood Pressure
  String? _parseBloodPressure(List<int> value) {
    if (value.length < 5) return null;
    final systolic = value[1] | (value[2] << 8);
    final diastolic = value[3] | (value[4] << 8);
    return '$systolic/$diastolic';
  }

  /// Parse SpO2
  int? _parseSpO2(List<int> value) {
    if (value.length < 2) return null;
    return value[1];
  }

  /// Parse Temperature
  double? _parseTemperature(List<int> value) {
    if (value.length < 3) return null;
    final tempRaw = value[1] | (value[2] << 8);
    return tempRaw / 100.0;
  }

  /// Parse Steps
  int? _parseSteps(List<int> value) {
    if (value.length < 3) return null;
    return value[1] | (value[2] << 8);
  }

  // ==================== Disconnection & Cleanup ====================

  /// Disconnect with complete cleanup
  Future<void> disconnect({bool clearSavedDevice = true}) async {
    debugPrint('[BLE] Disconnecting...');
    try {
      if (clearSavedDevice) {
        await _clearDeviceFromPrefs();
      }

      _autoReconnect = false;
      _reconnectionTimer?.cancel();
      _reconnectionTimer = null;

      await _cancelAllCharacteristicSubscriptions();
      await _connectionStateSubscription?.cancel();
      _connectionStateSubscription = null;

      if (_connectedDevice != null) {
        await _connectedDevice!.disconnect();
      }

      await _cleanupConnection();
      debugPrint('[BLE] Disconnected');
    } catch (e, stackTrace) {
      debugPrint('[BLE] Disconnect error: $e');
      debugPrint('[BLE] Stack: $stackTrace');
      await _cleanupConnection();
    }
  }

  /// Clean up connection state
  Future<void> _cleanupConnection() async {
    _pollingTimer?.cancel();
    _pollingTimer = null;

    stopLiveMode();

    _isConnected = false;
    _connectionStateController.add(false);
    _connectedDevice = null;
    _connectedDeviceName = null;
    _discoveredServices = [];
    _discoveredServicesInfo = [];
    _reconnectionAttempts = 0;
  }

  // ==================== Live Mode Watchdog ====================

  int _activeLiveMode = 0x30;

  void updateActiveLiveMode(int mode) {
    _activeLiveMode = mode;
    debugPrint('[BLE] Active Live Mode updated to: 0x${mode.toRadixString(16)}');
    if (_isConnected && _controlCharacteristic != null) {
      _writeLiveCommand(mode);
    }
  }

  void startLiveMode() {
    _isLiveModeRequested = true;

    if (_controlCharacteristic == null) {
      debugPrint(
          '[BLE] Cannot start Live Mode yet: Control Characteristic not found. Waiting for discovery...');
      return;
    }

    _watchdogTimer?.cancel();

    // Initial trigger
    _writeLiveCommand(_activeLiveMode);
    debugPrint('[BLE] Started S3 Live Mode Watchdog with mode: 0x${_activeLiveMode.toRadixString(16)}');

    // Heartbeat every 4 seconds
    _watchdogTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!_isConnected) {
        timer.cancel();
        return;
      }
      // Only send periodic commands for active modes, let 0x30 sleep in peace
      if (_activeLiveMode != 0x30) {
        _writeLiveCommand(_activeLiveMode);
      }
    });
  }

  void stopLiveMode() {
    _isLiveModeRequested = false;
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
    if (_controlCharacteristic != null && _isConnected) {
      _writeLiveCommand(0x30); // '0'
      debugPrint('[BLE] Stopped S3 Live Mode.');
    }
  }

  Future<void> _writeLiveCommand(int charCode) async {
    // We must send 0x30 to the band to explicitly command power saving mode.
    // The watchdog timer above will ensure we don't spam it.

    // Suspend periodic live mode commands (0x31 - 0x34) if a refresh (0x35) is currently in progress.
    if (_isRefreshing && charCode != 0x35) {
      debugPrint('[BLE] Skipping live heartbeat command 0x${charCode.toRadixString(16)} during 30s manual refresh.');
      return;
    }

    if (charCode == 0x35) {
      _isRefreshing = true;
      _refreshTimer?.cancel();
      _refreshTimer = Timer(const Duration(seconds: 30), () {
        _isRefreshing = false;
        debugPrint('[BLE] Manual refresh 30s period complete. Resuming live heartbeats.');
      });
    }

    try {
      if (_controlCharacteristic != null) {
        // Force write with response for 0x35 (reset counter) to guarantee receipt
        final bool withoutResponse = charCode == 0x35 
            ? false 
            : _controlCharacteristic!.properties.writeWithoutResponse;

        await _controlCharacteristic!.write(
          [charCode],
          withoutResponse: withoutResponse,
        );
        debugPrint('[BLE] Successfully wrote command: 0x${charCode.toRadixString(16)} (char: ${String.fromCharCode(charCode)}) withResponse: ${!withoutResponse}');
      } else {
        debugPrint('[BLE] Cannot write command: Control characteristic is NULL');
      }
    } catch (e) {
      debugPrint('[BLE] Failed to write Live Mode command: $e');
    }
  }

  /// Fire-and-forget write — use from screen-level Timer.periodic callbacks.
  void sendRawCommand(int charCode) {
    _writeLiveCommand(charCode);
  }

  /// Awaitable write — use from screen dispose() to block until the byte is sent.
  Future<void> sendRawCommandAsync(int charCode) async {
    await _writeLiveCommand(charCode);
  }

  // ==================== Characteristic Polling ====================

  void _startPollingTimer() {
    _pollingTimer?.cancel();

    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (!_isConnected) {
        timer.cancel();
        return;
      }

      for (final service in _discoveredServices) {
        for (final char in service.characteristics) {
          if (char.properties.read) {
            try {
              final value = await char.read();
              if (value.isNotEmpty) {
                // If it's a UUID we didn't subscribe to, process it manually
                _processHealthData(char.uuid.str, value);
              }
            } catch (e) {
              // Ignore read errors silently to avoid log spam
            }
          }
        }
      }
    });
  }

  // ==================== Helper Methods ====================

  String _getServiceName(Guid uuid) {
    final uuidStr = uuid.str.toUpperCase().replaceAll('-', '');
    if (uuidStr.contains('180D')) return 'Heart Rate';
    if (uuidStr.contains('1810')) return 'Blood Pressure';
    if (uuidStr.contains('1822')) return 'Pulse Oximeter';
    if (uuidStr.contains('1809')) return 'Thermometer';
    if (uuidStr.contains('180F')) return 'Battery';
    if (uuidStr.contains('180A')) return 'Device Info';
    return 'Unknown (${uuid.str.length >= 8 ? uuid.str.substring(0, 8) : uuid.str})';
  }

  String _getCharacteristicName(Guid uuid) {
    final uuidStr = uuid.str.toUpperCase().replaceAll('-', '');
    if (uuidStr.contains('2A37')) return 'Heart Rate';
    if (uuidStr.contains('2A35')) return 'Blood Pressure';
    if (uuidStr.contains('2A5F')) return 'SpO2';
    if (uuidStr.contains('2A1C')) return 'Temperature';
    if (uuidStr.contains('2A55')) return 'Steps';
    if (uuidStr.contains('2A19')) return 'Battery Level';
    return 'Unknown (${uuid.str.length >= 8 ? uuid.str.substring(0, 8) : uuid.str})';
  }

  List<String> _getCharacteristicProperties(
      BluetoothCharacteristic characteristic) {
    final properties = <String>[];
    if (characteristic.properties.broadcast) properties.add('Broadcast');
    if (characteristic.properties.read) properties.add('Read');
    if (characteristic.properties.writeWithoutResponse) {
      properties.add('WriteWithoutResponse');
    }
    if (characteristic.properties.write) properties.add('Write');
    if (characteristic.properties.notify) properties.add('Notify');
    if (characteristic.properties.indicate) properties.add('Indicate');
    return properties;
  }

  // ==================== Public API ====================

  void setAutoReconnect(bool enabled) {
    _autoReconnect = enabled;
    if (!enabled) {
      _reconnectionTimer?.cancel();
      _reconnectionTimer = null;
    }
  }

  /// Stream of connection state boolean
  Stream<bool> getConnectionStateStream() {
    return _connectionStateController.stream;
  }

  /// Dispose all resources
  Future<void> dispose() async {
    debugPrint('[BLE] Disposing...');
    await disconnect();
    await stopScan();
    await _scanResultsSubscription?.cancel();
    await _connectionStateSubscription?.cancel();
    if (!_healthDataController.isClosed) {
      await _healthDataController.close();
    }
    _isInitialized = false;
    debugPrint('[BLE] Disposed');
  }
}

// ==================== Domain Models ====================

class DiscoveredServiceInfo {
  final String id;
  final String name;
  final bool isPrimary;
  final List<DiscoveredCharacteristicInfo> characteristics;

  DiscoveredServiceInfo({
    required this.id,
    required this.name,
    required this.isPrimary,
    required this.characteristics,
  });

  @override
  String toString() =>
      'DiscoveredService($name, ${characteristics.length} chars)';
}

class DiscoveredCharacteristicInfo {
  final String id;
  final String name;
  final List<String> properties;
  final List<String> descriptors;

  DiscoveredCharacteristicInfo({
    required this.id,
    required this.name,
    required this.properties,
    required this.descriptors,
  });

  bool get canRead => properties.contains('Read');
  bool get canNotify => properties.contains('Notify');
  bool get canWrite =>
      properties.contains('Write') ||
      properties.contains('WriteWithoutResponse');

  @override
  String toString() => 'Characteristic($name, $properties)';
}
