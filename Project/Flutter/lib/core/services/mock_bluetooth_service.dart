import 'dart:async';
import 'dart:math';

class MockBluetoothService {
  static final MockBluetoothService _instance = MockBluetoothService._internal();
  factory MockBluetoothService() => _instance;
  MockBluetoothService._internal();

  bool _isConnected = false;
  String? _connectedDeviceName;
  Timer? _dataTimer;
  
  // Data streams
  final StreamController<Map<String, dynamic>> _healthDataController = 
      StreamController<Map<String, dynamic>>.broadcast();
  
  Stream<Map<String, dynamic>> get healthDataStream => _healthDataController.stream;

  // Connection state
  bool get isConnected => _isConnected;
  String? get connectedDeviceName => _connectedDeviceName;

  // Initialize mock Bluetooth
  Future<bool> initialize() async {
    // Simulate initialization delay
    await Future.delayed(const Duration(milliseconds: 500));
    return true;
  }

  // Scan for mock devices
  Future<List<Map<String, dynamic>>> scanForDevices({Duration timeout = const Duration(seconds: 5)}) async {
    // Simulate scanning delay
    await Future.delayed(const Duration(seconds: 2));
    
    return [
      {
        'id': 'device_1',
        'name': 'Smart Watch Pro',
        'type': 'Heart Rate Monitor',
        'isAvailable': true,
      },
      {
        'id': 'device_2', 
        'name': 'Fitness Tracker',
        'type': 'Activity Monitor',
        'isAvailable': true,
      },
      {
        'id': 'device_3',
        'name': 'Blood Pressure Monitor',
        'type': 'BP Monitor',
        'isAvailable': false,
      },
    ];
  }

  // Connect to mock device
  Future<bool> connectToDevice(dynamic device) async {
    // Simulate connection delay
    await Future.delayed(const Duration(seconds: 2));
    
    _isConnected = true;
    _connectedDeviceName = device['name'] ?? 'Unknown Device';
    
    // Start sending mock data
    _startMockDataStream();
    
    return true;
  }

  // Start mock data stream
  void _startMockDataStream() {
    _dataTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (_isConnected) {
        _healthDataController.add(_generateMockHealthData());
      }
    });
  }

  // Generate mock health data
  Map<String, dynamic> _generateMockHealthData() {
    final random = Random();
    
    return {
      'heartRate': 70 + random.nextInt(20), // 70-90 BPM
      'bloodPressure': '${110 + random.nextInt(20)}/${70 + random.nextInt(10)}',
      'oxygenSaturation': 95 + random.nextInt(5), // 95-100%
      'steps': 1000 + random.nextInt(500), // 1000-1500 steps
      'temperature': 36.5 + (random.nextDouble() * 1.0), // 36.5-37.5°C
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };
  }

  // Disconnect from device
  Future<void> disconnect() async {
    _isConnected = false;
    _connectedDeviceName = null;
    _dataTimer?.cancel();
    _dataTimer = null;
  }

  // Get mock health data for testing
  Map<String, dynamic> getMockHealthData() {
    return _generateMockHealthData();
  }

  // Dispose resources
  void dispose() {
    _dataTimer?.cancel();
    _healthDataController.close();
  }
}



