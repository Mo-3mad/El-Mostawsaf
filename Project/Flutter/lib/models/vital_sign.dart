/// Enum representing different types of vital signs
enum VitalSignType {
  heartRate('HeartRate'),
  spO2('SpO2'),
  bloodPressure('BloodPressure'),
  temperature('Temp');

  const VitalSignType(this.value);
  final String value;

  @override
  String toString() => value;

  static VitalSignType fromString(String value) {
    return VitalSignType.values.firstWhere(
      (type) => type.value == value,
      orElse: () => throw ArgumentError('Invalid VitalSignType: $value'),
    );
  }
}

/// Model representing a vital sign reading
class VitalSign {
  final int? id; // Nullable for auto-increment in local DB
  final String patientId; // Links to Firebase UID
  final String deviceId; // To track source device
  final VitalSignType type;
  final double value; // Main reading
  final double? secondaryValue; // e.g., diastolic BP
  final DateTime timestamp;
  final double quality; // 0.0 to 1.0 validation metric
  final bool isSynced; // 0 = unsynced, 1 = synced with Firestore
  final DateTime lastUpdated; // UTC ISO 8601 for LWW conflict resolution

  VitalSign({
    this.id,
    required this.patientId,
    required this.deviceId,
    required this.type,
    required this.value,
    this.secondaryValue,
    required this.timestamp,
    required this.quality,
    this.isSynced = false,
    DateTime? lastUpdated,
  }) : lastUpdated = lastUpdated ?? DateTime.now().toUtc(),
       assert(quality >= 0.0 && quality <= 1.0,
           'Quality must be between 0.0 and 1.0');

  /// Create VitalSign from database map
  factory VitalSign.fromMap(Map<String, dynamic> map) {
    return VitalSign(
      id: map['id'] as int?,
      patientId: map['patient_id'] as String,
      deviceId: map['device_id'] as String,
      type: VitalSignType.fromString(map['type'] as String),
      value: map['value'] as double,
      secondaryValue: map['secondary_value'] as double?,
      timestamp: DateTime.parse(map['timestamp'] as String),
      quality: map['quality'] as double,
      isSynced: (map['is_synced'] as int? ?? 0) == 1,
      lastUpdated: map['last_updated'] != null
          ? DateTime.parse(map['last_updated'] as String).toUtc()
          : DateTime.now().toUtc(),
    );
  }

  /// Convert VitalSign to database map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'patient_id': patientId,
      'device_id': deviceId,
      'type': type.value,
      'value': value,
      'secondary_value': secondaryValue,
      'timestamp': timestamp.toIso8601String(),
      'quality': quality,
      'is_synced': isSynced ? 1 : 0,
      'last_updated': lastUpdated.toIso8601String(),
    };
  }

  /// Create VitalSign from JSON
  factory VitalSign.fromJson(Map<String, dynamic> json) {
    return VitalSign(
      id: json['id'] as int?,
      patientId: json['patientId'] as String,
      deviceId: json['deviceId'] as String,
      type: VitalSignType.fromString(json['type'] as String),
      value: json['value'] as double,
      secondaryValue: json['secondaryValue'] as double?,
      timestamp: DateTime.parse(json['timestamp'] as String),
      quality: json['quality'] as double,
      isSynced: json['isSynced'] as bool? ?? false,
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.parse(json['lastUpdated'] as String).toUtc()
          : DateTime.now().toUtc(),
    );
  }

  /// Convert VitalSign to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'patientId': patientId,
      'deviceId': deviceId,
      'type': type.value,
      'value': value,
      'secondaryValue': secondaryValue,
      'timestamp': timestamp.toIso8601String(),
      'quality': quality,
      'isSynced': isSynced,
      'lastUpdated': lastUpdated.toIso8601String(),
    };
  }

  /// Create a copy of the vital sign with updated values
  VitalSign copyWith({
    int? id,
    String? patientId,
    String? deviceId,
    VitalSignType? type,
    double? value,
    double? secondaryValue,
    DateTime? timestamp,
    double? quality,
    bool? isSynced,
    DateTime? lastUpdated,
  }) {
    return VitalSign(
      id: id ?? this.id,
      patientId: patientId ?? this.patientId,
      deviceId: deviceId ?? this.deviceId,
      type: type ?? this.type,
      value: value ?? this.value,
      secondaryValue: secondaryValue ?? this.secondaryValue,
      timestamp: timestamp ?? this.timestamp,
      quality: quality ?? this.quality,
      isSynced: isSynced ?? this.isSynced,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  @override
  String toString() {
    return 'VitalSign(id: $id, patientId: $patientId, deviceId: $deviceId, '
        'type: $type, value: $value, secondaryValue: $secondaryValue, '
        'timestamp: $timestamp, quality: $quality, '
        'isSynced: $isSynced, lastUpdated: $lastUpdated)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is VitalSign &&
        other.id == id &&
        other.patientId == patientId &&
        other.deviceId == deviceId &&
        other.type == type &&
        other.value == value &&
        other.secondaryValue == secondaryValue &&
        other.timestamp == timestamp &&
        other.quality == quality &&
        other.isSynced == isSynced &&
        other.lastUpdated == lastUpdated;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      patientId,
      deviceId,
      type,
      value,
      secondaryValue,
      timestamp,
      quality,
      isSynced,
      lastUpdated,
    );
  }
}
