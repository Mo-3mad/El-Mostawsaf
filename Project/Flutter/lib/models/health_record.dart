// TODO: Uncomment when implementing Firebase functionality
// import 'package:cloud_firestore/cloud_firestore.dart';

class HealthRecord {
  final String? id;
  final String userId;
  final int? heartRate;
  final String? bloodPressure;
  final int? oxygenSaturation;
  final int? steps;
  final double? sleepHours;
  final double? weight;
  final double? height;
  final double? temperature;
  final int? sleepScore;
  final String? notes;
  final DateTime timestamp;
  final String? deviceId;
  final int? battery;

  HealthRecord({
    this.id,
    required this.userId,
    this.heartRate,
    this.bloodPressure,
    this.oxygenSaturation,
    this.steps,
    this.sleepHours,
    this.weight,
    this.height,
    this.temperature,
    this.sleepScore,
    this.notes,
    required this.timestamp,
    this.deviceId,
    this.battery,
  });

  // Create from Firestore document - Mock implementation
  // TODO: Uncomment when implementing Firebase functionality
  // factory HealthRecord.fromFirestore(DocumentSnapshot doc) {
  //   final data = doc.data() as Map<String, dynamic>;
  //   return HealthRecord(
  //     id: doc.id,
  //     userId: data['userId'] ?? '',
  //     heartRate: data['heartRate'],
  //     bloodPressure: data['bloodPressure'],
  //     oxygenSaturation: data['oxygenSaturation'],
  //     steps: data['steps'],
  //     sleepHours: data['sleepHours']?.toDouble(),
  //     weight: data['weight']?.toDouble(),
  //     height: data['height']?.toDouble(),
  //     temperature: data['temperature']?.toDouble(),
  //     notes: data['notes'],
  //     timestamp: (data['timestamp'] as Timestamp).toDate(),
  //     deviceId: data['deviceId'],
  //   );
  // }

  // Create from Map
  factory HealthRecord.fromMap(Map<String, dynamic> data) {
    DateTime parsedTimestamp;
    var rawTimestamp = data['timestamp'];
    
    if (rawTimestamp is int) {
      parsedTimestamp = DateTime.fromMillisecondsSinceEpoch(rawTimestamp);
    } else if (rawTimestamp is String) {
      parsedTimestamp = DateTime.parse(rawTimestamp);
    } else {
      parsedTimestamp = DateTime.now();
    }

    return HealthRecord(
      id: data['id']?.toString(),
      userId: data['userId']?.toString() ?? '',
      heartRate: data['heartRate'],
      bloodPressure: data['bloodPressure']?.toString(),
      oxygenSaturation: data['oxygenSaturation'],
      steps: data['steps'],
      sleepHours: data['sleepHours']?.toDouble(),
      weight: data['weight']?.toDouble(),
      height: data['height']?.toDouble(),
      temperature: data['temperature']?.toDouble(),
      sleepScore: data['sleepScore'],
      notes: data['notes']?.toString(),
      timestamp: parsedTimestamp,
      deviceId: data['deviceId']?.toString(),
      battery: data['battery'],
    );
  }

  // Convert to Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'heartRate': heartRate,
      'bloodPressure': bloodPressure,
      'oxygenSaturation': oxygenSaturation,
      'steps': steps,
      'sleepHours': sleepHours,
      'weight': weight,
      'height': height,
      'temperature': temperature,
      'sleepScore': sleepScore,
      'notes': notes,
      // TODO: Uncomment when implementing Firebase functionality
      // 'timestamp': Timestamp.fromDate(timestamp),
      'timestamp': timestamp.toIso8601String(),
      'deviceId': deviceId,
      'battery': battery,
    };
  }

  // Copy with new values
  HealthRecord copyWith({
    String? id,
    String? userId,
    int? heartRate,
    String? bloodPressure,
    int? oxygenSaturation,
    int? steps,
    double? sleepHours,
    double? weight,
    double? height,
    double? temperature,
    String? notes,
    DateTime? timestamp,
    String? deviceId,
    int? battery,
  }) {
    return HealthRecord(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      heartRate: heartRate ?? this.heartRate,
      bloodPressure: bloodPressure ?? this.bloodPressure,
      oxygenSaturation: oxygenSaturation ?? this.oxygenSaturation,
      steps: steps ?? this.steps,
      sleepHours: sleepHours ?? this.sleepHours,
      weight: weight ?? this.weight,
      height: height ?? this.height,
      temperature: temperature ?? this.temperature,
      notes: notes ?? this.notes,
      timestamp: timestamp ?? this.timestamp,
      deviceId: deviceId ?? this.deviceId,
      battery: battery ?? this.battery,
    );
  }

  // Get health status based on vital signs
  String getHealthStatus() {
    int score = 0;
    
    // Heart rate assessment (normal: 60-100 BPM)
    if (heartRate != null) {
      if (heartRate! >= 60 && heartRate! <= 100) {
        score += 2;
      } else if (heartRate! >= 50 && heartRate! <= 110) {
        score += 1;
      }
    }
    
    // Blood pressure assessment (normal: <120/80)
    if (bloodPressure != null) {
      final parts = bloodPressure!.split('/');
      if (parts.length == 2) {
        final systolic = int.tryParse(parts[0]);
        final diastolic = int.tryParse(parts[1]);
        if (systolic != null && diastolic != null) {
          if (systolic < 120 && diastolic < 80) {
            score += 2;
          } else if (systolic < 140 && diastolic < 90) {
            score += 1;
          }
        }
      }
    }
    
    // Oxygen saturation assessment (normal: >95%)
    if (oxygenSaturation != null) {
      if (oxygenSaturation! >= 95) {
        score += 2;
      } else if (oxygenSaturation! >= 90) {
        score += 1;
      }
    }
    
    // Determine status
    if (score >= 5) return 'Excellent';
    if (score >= 3) return 'Good';
    if (score >= 1) return 'Fair';
    return 'Needs Attention';
  }

  // Get health score (0-100)
  int getHealthScore() {
    int score = 0;
    int total = 0;
    
    if (heartRate != null) {
      total += 2;
      if (heartRate! >= 60 && heartRate! <= 100) {
        score += 2;
      } else if (heartRate! >= 50 && heartRate! <= 110) {
        score += 1;
      }
    }
    
    if (bloodPressure != null) {
      total += 2;
      final parts = bloodPressure!.split('/');
      if (parts.length == 2) {
        final systolic = int.tryParse(parts[0]);
        final diastolic = int.tryParse(parts[1]);
        if (systolic != null && diastolic != null) {
          if (systolic < 120 && diastolic < 80) {
            score += 2;
          } else if (systolic < 140 && diastolic < 90) {
            score += 1;
          }
        }
      }
    }
    
    if (oxygenSaturation != null) {
      total += 2;
      if (oxygenSaturation! >= 95) {
        score += 2;
      } else if (oxygenSaturation! >= 90) {
        score += 1;
      }
    }
    
    if (total == 0) return 0;
    return ((score / total) * 100).round();
  }

  @override
  String toString() {
    return 'HealthRecord(id: $id, heartRate: $heartRate, bloodPressure: $bloodPressure, oxygenSaturation: $oxygenSaturation, steps: $steps, timestamp: $timestamp)';
  }
}
