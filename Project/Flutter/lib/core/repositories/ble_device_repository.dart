import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../services/bluetooth_service.dart' as app_bluetooth;
import '../domain/entities/ble_device.dart';

abstract class BleDeviceRepository {
  Future<List<ScanResult>> scanForDevices({
    required Duration timeout,
    List<Guid>? serviceIds,
    bool allowDuplicates = false,
  });

  Future<bool> connectToDevice(BluetoothDevice device, {Duration? timeout});

  Future<void> disconnectDevice(BluetoothDevice device);

  Stream<BluetoothConnectionState> getConnectionState(BluetoothDevice device);

  bool get isScanning;

  Stream<List<ScanResult>> get scanResults;

  Future<void> stopScan();

  Future<bool> isAdapterEnabled();

  // Service discovery methods
  Future<List<BleService>> discoverServices(BluetoothDevice device);
  List<BleService> getDiscoveredServices();
  BleService? getServiceById(String serviceId);
  List<BleCharacteristic> getCharacteristicsByService(String serviceId);
  BleCharacteristic? getCharacteristicById(String characteristicId);
}

class BleDeviceRepositoryImpl implements BleDeviceRepository {
  final app_bluetooth.BleService _bluetoothService;

  BleDeviceRepositoryImpl() : _bluetoothService = app_bluetooth.BleService();

  @override
  Future<List<ScanResult>> scanForDevices({
    required Duration timeout,
    List<Guid>? serviceIds,
    bool allowDuplicates = false,
  }) async {
    try {
      return await _bluetoothService.scanForDevices(
        timeout: timeout,
      );
    } catch (e) {
      debugPrint('Error scanning for devices: $e');
      rethrow;
    }
  }

  @override
  Future<bool> connectToDevice(BluetoothDevice device,
      {Duration? timeout}) async {
    try {
      // The timeout parameter is passed for future use if needed
      return await _bluetoothService.connectToDevice(device);
    } catch (e) {
      debugPrint('Error connecting to device: $e');
      rethrow;
    }
  }

  @override
  Future<void> disconnectDevice(BluetoothDevice device) async {
    try {
      await _bluetoothService.disconnect();
    } catch (e) {
      debugPrint('Error disconnecting from device: $e');
      rethrow;
    }
  }

  @override
  Stream<BluetoothConnectionState> getConnectionState(BluetoothDevice device) {
    return device.connectionState;
  }

  @override
  bool get isScanning =>
      false; // Placeholder - not directly available in current implementation

  @override
  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;

  @override
  Future<void> stopScan() async {
    await FlutterBluePlus.stopScan();
  }

  @override
  Future<bool> isAdapterEnabled() async {
    final adapterState = await FlutterBluePlus.adapterState.first;
    return adapterState == BluetoothAdapterState.on;
  }

  // Service discovery implementation
  @override
  Future<List<BleService>> discoverServices(BluetoothDevice device) async {
    try {
      // Connect to the device to trigger service discovery
      final connected = await connectToDevice(device);
      if (!connected) {
        throw Exception('Failed to connect to device for service discovery');
      }

      // Get discovered services from the BluetoothService and convert to domain entities
      return _bluetoothService.discoveredServices
          .map((service) => _convertToDomainService(service))
          .toList();
    } catch (e) {
      debugPrint('Error discovering services: $e');
      rethrow;
    }
  }

  @override
  List<BleService> getDiscoveredServices() {
    // Get discovered services from the BluetoothService and convert to domain entities
    return _bluetoothService.discoveredServices
        .map((service) => _convertToDomainService(service))
        .toList();
  }

  @override
  BleService? getServiceById(String serviceId) {
    final services = getDiscoveredServices();
    try {
      return services.firstWhere(
        (service) => service.id.toUpperCase().contains(serviceId.toUpperCase()),
      );
    } catch (e) {
      return null;
    }
  }

  @override
  List<BleCharacteristic> getCharacteristicsByService(String serviceId) {
    final service = getServiceById(serviceId);
    return service?.characteristics ?? [];
  }

  @override
  BleCharacteristic? getCharacteristicById(String characteristicId) {
    final services = getDiscoveredServices();

    for (var service in services) {
      for (var characteristic in service.characteristics) {
        if (characteristic.id
            .toUpperCase()
            .contains(characteristicId.toUpperCase())) {
          return characteristic;
        }
      }
    }

    return null;
  }

  // Helper method to convert service layer DiscoveredServiceInfo to domain BleService
  BleService _convertToDomainService(
      app_bluetooth.DiscoveredServiceInfo service) {
    return BleService(
      id: service.id,
      name: service.name,
      isPrimary: service.isPrimary,
      characteristics: service.characteristics
          .map((c) => _convertToDomainCharacteristic(c))
          .toList(),
    );
  }

  // Helper method to convert service layer DiscoveredCharacteristicInfo to domain BleCharacteristic
  BleCharacteristic _convertToDomainCharacteristic(
      app_bluetooth.DiscoveredCharacteristicInfo characteristic) {
    return BleCharacteristic(
      id: characteristic.id,
      name: characteristic.name,
      properties: characteristic.properties,
      descriptors: characteristic.descriptors,
      value: const [],
    );
  }
}
