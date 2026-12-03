import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../repositories/ble_device_repository.dart';
import '../entities/ble_device.dart';

abstract class ScanForDevicesUseCase {
  Future<List<BleDevice>> call({
    required Duration timeout,
    List<String>? serviceUuids,
  });
}

class ScanForDevicesUseCaseImpl implements ScanForDevicesUseCase {
  final BleDeviceRepository _repository;

  ScanForDevicesUseCaseImpl(this._repository);

  @override
  Future<List<BleDevice>> call({
    required Duration timeout,
    List<String>? serviceUuids,
  }) async {
    try {
      // Stop any ongoing scan
      await _repository.stopScan();

      // Start scanning
      final results = await _repository.scanForDevices(
        timeout: timeout,
      );

      // Filter for health-related devices if service UUIDs are specified
      final devices = results
          .map((result) => BleDevice.fromScanResult(result))
          .where((device) {
        if (serviceUuids != null && serviceUuids.isNotEmpty) {
          // In a real implementation, we would check if the device advertises
          // any of the specified service UUIDs
          return true; // For now, return all devices
        }
        return true;
      }).toList();

      return devices;
    } catch (e) {
      debugPrint('Error scanning for devices: $e');
      return [];
    }
  }
}
