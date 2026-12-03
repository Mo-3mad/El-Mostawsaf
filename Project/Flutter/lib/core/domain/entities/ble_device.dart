import 'package:flutter_blue_plus/flutter_blue_plus.dart';

class BleDevice {
  final String id;
  final String name;
  final int rssi;
  final String deviceId;
  final bool isConnected;
  final List<BleService> services;

  BleDevice({
    required this.id,
    required this.name,
    required this.rssi,
    required this.deviceId,
    this.isConnected = false,
    this.services = const [],
  });

  factory BleDevice.fromScanResult(ScanResult result) {
    final name = result.device.platformName.isNotEmpty
        ? result.device.platformName
        : result.advertisementData.advName.isNotEmpty
            ? result.advertisementData.advName
            : result.device.remoteId.str;
    return BleDevice(
      id: result.device.remoteId.str,
      name: name,
      rssi: result.rssi,
      deviceId: result.device.remoteId.str,
      isConnected: false,
    );
  }

  // Create from BluetoothDevice with discovered services
  factory BleDevice.fromBluetoothDevice(
      BluetoothDevice device, List<BleService> services) {
    return BleDevice(
      id: device.remoteId.str,
      name: device.platformName.isNotEmpty
          ? device.platformName
          : 'Unknown Device',
      rssi: -100, // RSSI not available after connection
      deviceId: device.remoteId.str,
      isConnected: true,
      services: services,
    );
  }

  // Copy with new values
  BleDevice copyWith({
    String? id,
    String? name,
    int? rssi,
    String? deviceId,
    bool? isConnected,
    List<BleService>? services,
  }) {
    return BleDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      rssi: rssi ?? this.rssi,
      deviceId: deviceId ?? this.deviceId,
      isConnected: isConnected ?? this.isConnected,
      services: services ?? this.services,
    );
  }

  @override
  String toString() {
    return 'BleDevice(id: $id, name: $name, rssi: $rssi, deviceId: $deviceId, isConnected: $isConnected, services: ${services.length})';
  }
}

class BleService {
  final String id;
  final String name;
  final bool isPrimary;
  final List<BleCharacteristic> characteristics;

  BleService({
    required this.id,
    required this.name,
    required this.isPrimary,
    this.characteristics = const [],
  });

  // Create from discovered service data
  factory BleService.fromDiscoveredService(DiscoveredService service) {
    return BleService(
      id: service.id,
      name: service.name,
      isPrimary: service.isPrimary,
      characteristics: service.characteristics
          .map((c) => BleCharacteristic.fromDiscoveredCharacteristic(c))
          .toList(),
    );
  }

  // Get characteristics with specific properties
  List<BleCharacteristic> getCharacteristicsWithProperty(String property) {
    return characteristics
        .where((c) => c.properties.contains(property))
        .toList();
  }

  // Get readable characteristics
  List<BleCharacteristic> get readableCharacteristics {
    return getCharacteristicsWithProperty('Read');
  }

  // Get notifiable characteristics
  List<BleCharacteristic> get notifiableCharacteristics {
    return getCharacteristicsWithProperty('Notify');
  }

  // Get writable characteristics
  List<BleCharacteristic> get writableCharacteristics {
    return getCharacteristicsWithProperty('Write');
  }

  @override
  String toString() {
    return 'BleService(id: $id, name: $name, isPrimary: $isPrimary, characteristics: ${characteristics.length})';
  }
}

class BleCharacteristic {
  final String id;
  final String name;
  final List<String> properties;
  final List<String> descriptors;
  final List<int> value;

  BleCharacteristic({
    required this.id,
    required this.name,
    required this.properties,
    required this.descriptors,
    this.value = const [],
  });

  // Create from discovered characteristic data
  factory BleCharacteristic.fromDiscoveredCharacteristic(
      DiscoveredCharacteristic characteristic) {
    return BleCharacteristic(
      id: characteristic.id,
      name: characteristic.name,
      properties: characteristic.properties,
      descriptors: characteristic.descriptors,
      value: const [],
    );
  }

  // Check if characteristic has specific property
  bool hasProperty(String property) {
    return properties.contains(property);
  }

  // Check if characteristic is readable
  bool get isReadable => hasProperty('Read');

  // Check if characteristic is notifiable
  bool get isNotifiable => hasProperty('Notify');

  // Check if characteristic is writable
  bool get isWritable =>
      hasProperty('Write') || hasProperty('WriteWithoutResponse');

  @override
  String toString() {
    return 'BleCharacteristic(id: $id, name: $name, properties: $properties)';
  }
}

// Helper class to represent discovered service data (framework-agnostic)
class DiscoveredService {
  final String id;
  final String name;
  final bool isPrimary;
  final List<DiscoveredCharacteristic> characteristics;

  DiscoveredService({
    required this.id,
    required this.name,
    required this.isPrimary,
    required this.characteristics,
  });
}

// Helper class to represent discovered characteristic data (framework-agnostic)
class DiscoveredCharacteristic {
  final String id;
  final String name;
  final List<String> properties;
  final List<String> descriptors;

  DiscoveredCharacteristic({
    required this.id,
    required this.name,
    required this.properties,
    required this.descriptors,
  });
}
