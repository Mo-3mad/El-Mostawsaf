import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../core/domain/usecases/scan_for_devices_usecase.dart';
import '../core/domain/entities/ble_device.dart';
import '../core/repositories/ble_device_repository.dart';

class BleDeviceProvider with ChangeNotifier {
  final ScanForDevicesUseCase _scanForDevicesUseCase;
  final BleDeviceRepository _bleDeviceRepository;

  List<BleDevice> _availableDevices = [];
  BleDevice? _selectedDevice;
  bool _isScanning = false;
  String? _error;

  BleDeviceProvider({
    required ScanForDevicesUseCase scanForDevicesUseCase,
    required BleDeviceRepository bleDeviceRepository,
  })  : _scanForDevicesUseCase = scanForDevicesUseCase,
        _bleDeviceRepository = bleDeviceRepository;

  // Factory constructor to create with dependencies
  factory BleDeviceProvider.create() {
    final repository = BleDeviceRepositoryImpl();
    final scanUseCase = ScanForDevicesUseCaseImpl(repository);

    return BleDeviceProvider(
      scanForDevicesUseCase: scanUseCase,
      bleDeviceRepository: repository,
    );
  }

  // Getters
  List<BleDevice> get availableDevices => _availableDevices;
  BleDevice? get selectedDevice => _selectedDevice;
  bool get isScanning => _isScanning;
  String? get error => _error;

  // Scan for nearby BLE devices
  Future<void> startDeviceDiscovery(
      {Duration timeout = const Duration(seconds: 10)}) async {
    _isScanning = true;
    _error = null;
    notifyListeners();

    try {
      _availableDevices = await _scanForDevicesUseCase(
        timeout: timeout,
        serviceUuids: [
          // Health device service UUIDs
          '180D', // Heart Rate
          '1810', // Blood Pressure
          '1822', // Glucose
          '180F', // Battery Service
        ],
      );
      _isScanning = false;
      notifyListeners();
    } catch (e) {
      _isScanning = false;
      _error = e.toString();
      notifyListeners();
    }
  }

  // Select a device
  void selectDevice(BleDevice device) {
    _selectedDevice = device;
    notifyListeners();
  }

  // Clear selection
  void clearSelection() {
    _selectedDevice = null;
    notifyListeners();
  }

  // Connect to the selected device
  Future<bool> connectToDevice() async {
    if (_selectedDevice == null) {
      _error = 'No device selected';
      notifyListeners();
      return false;
    }

    try {
      final device = await _findBluetoothDeviceById(_selectedDevice!.deviceId);
      final result = await _bleDeviceRepository.connectToDevice(device);
      if (result) {
        _selectedDevice = _selectedDevice!.copyWith(isConnected: true);
      }
      notifyListeners();
      return result;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  // Helper method to find the actual BluetoothDevice by ID
  Future<BluetoothDevice> _findBluetoothDeviceById(String deviceId) async {
    // We need to scan again to get the actual BluetoothDevice object
    final results = await _bleDeviceRepository.scanForDevices(
      timeout: const Duration(seconds: 5),
    );

    return results
        .firstWhere(
          (result) => result.device.remoteId.str == deviceId,
          orElse: () => throw Exception('Device not found'),
        )
        .device;
  }

  // Disconnect from device
  Future<void> disconnectFromDevice() async {
    if (_selectedDevice != null) {
      try {
        final device =
            await _findBluetoothDeviceById(_selectedDevice!.deviceId);
        await _bleDeviceRepository.disconnectDevice(device);
        _selectedDevice = _selectedDevice!.copyWith(isConnected: false);
        notifyListeners();
      } catch (e) {
        _error = e.toString();
        notifyListeners();
      }
    }
  }

  // Clear error
  void clearError() {
    _error = null;
    notifyListeners();
  }
}

extension BleDeviceExtension on BleDevice {
  BleDevice copyWith({bool? isConnected}) {
    return BleDevice(
      id: id,
      name: name,
      rssi: rssi,
      deviceId: deviceId,
      isConnected: isConnected ?? this.isConnected,
      services: services,
    );
  }
}
