/// Medical History Model
///
/// Stores patient's medical profile for AI analysis
class MedicalHistory {
  final String userId;
  final List<String> chronicDiseases;
  final List<String> allergies;
  final List<String> currentMedications;
  final double? height;
  final double? weight;
  final String? bloodType;
  final String? gender;
  final String? occupation;
  final String? maritalStatus;
  final String? emergencyContactName;
  final String? emergencyContactPhone;
  final String? emergencyContactRelation;
  final String? insuranceProvider;
  final String? insuranceNumber;
  final String? notes;

  MedicalHistory({
    required this.userId,
    this.chronicDiseases = const [],
    this.allergies = const [],
    this.currentMedications = const [],
    this.height,
    this.weight,
    this.bloodType,
    this.gender,
    this.occupation,
    this.maritalStatus,
    this.emergencyContactName,
    this.emergencyContactPhone,
    this.emergencyContactRelation,
    this.insuranceProvider,
    this.insuranceNumber,
    this.notes,
  });

  /// Create from JSON
  factory MedicalHistory.fromJson(Map<String, dynamic> json) {
    return MedicalHistory(
      userId: json['user_id'] as String,
      chronicDiseases: json['chronic_diseases'] != null
          ? (json['chronic_diseases'] is String 
              ? List<String>.from(json['chronic_diseases'].replaceAll(RegExp(r'[{}\[\]" ]'), '').split(',').where((s) => s.isNotEmpty))
              : List<String>.from(json['chronic_diseases']))
          : [],
      allergies: json['allergies'] != null
          ? (json['allergies'] is String
              ? List<String>.from(json['allergies'].replaceAll(RegExp(r'[{}\[\]" ]'), '').split(',').where((s) => s.isNotEmpty))
              : List<String>.from(json['allergies']))
          : [],
      currentMedications: json['current_medications'] != null
          ? (json['current_medications'] is String
              ? List<String>.from(json['current_medications'].replaceAll(RegExp(r'[{}\[\]" ]'), '').split(',').where((s) => s.isNotEmpty))
              : List<String>.from(json['current_medications']))
          : [],
      height: json['height'] != null ? (json['height'] as num).toDouble() : null,
      weight: json['weight'] != null ? (json['weight'] as num).toDouble() : null,
      bloodType: json['blood_type'] as String?,
      gender: json['gender'] as String?,
      occupation: json['occupation'] as String?,
      maritalStatus: json['marital_status'] as String?,
      emergencyContactName: json['emergency_contact_name'] as String?,
      emergencyContactPhone: json['emergency_contact_phone'] as String?,
      emergencyContactRelation: json['emergency_contact_relation'] as String?,
      insuranceProvider: json['insurance_provider'] as String?,
      insuranceNumber: json['insurance_number'] as String?,
      notes: json['notes'] as String?,
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'chronic_diseases': chronicDiseases,
      'allergies': allergies,
      'current_medications': currentMedications,
      'height': height,
      'weight': weight,
      'blood_type': bloodType,
      'gender': gender,
      'occupation': occupation,
      'marital_status': maritalStatus,
      'emergency_contact_name': emergencyContactName,
      'emergency_contact_phone': emergencyContactPhone,
      'emergency_contact_relation': emergencyContactRelation,
      'insurance_provider': insuranceProvider,
      'insurance_number': insuranceNumber,
      'notes': notes,
    };
  }

  /// Create from Map (for SQLite)
  factory MedicalHistory.fromMap(Map<String, dynamic> map) {
    return MedicalHistory(
      userId: map['user_id'] as String,
      chronicDiseases: map['chronic_diseases'] != null && map['chronic_diseases'].toString().isNotEmpty
          ? List<String>.from(map['chronic_diseases'].toString().split(',').where((s) => s.trim().isNotEmpty))
          : [],
      allergies: map['allergies'] != null && map['allergies'].toString().isNotEmpty
          ? List<String>.from(map['allergies'].toString().split(',').where((s) => s.trim().isNotEmpty))
          : [],
      currentMedications: map['current_medications'] != null && map['current_medications'].toString().isNotEmpty
          ? List<String>.from(map['current_medications'].toString().split(',').where((s) => s.trim().isNotEmpty))
          : [],
      height: map['height'] != null ? (map['height'] as num).toDouble() : null,
      weight: map['weight'] != null ? (map['weight'] as num).toDouble() : null,
      bloodType: map['blood_type'] as String?,
      gender: map['gender'] as String?,
      occupation: map['occupation'] as String?,
      maritalStatus: map['marital_status'] as String?,
      emergencyContactName: map['emergency_contact_name'] as String?,
      emergencyContactPhone: map['emergency_contact_phone'] as String?,
      emergencyContactRelation: map['emergency_contact_relation'] as String?,
      insuranceProvider: map['insurance_provider'] as String?,
      insuranceNumber: map['insurance_number'] as String?,
      notes: map['notes'] as String?,
    );
  }

  /// Convert to Map (for SQLite)
  Map<String, dynamic> toMap() {
    return {
      'user_id': userId,
      'chronic_diseases': chronicDiseases.join(','),
      'allergies': allergies.join(','),
      'current_medications': currentMedications.join(','),
      'height': height,
      'weight': weight,
      'blood_type': bloodType,
      'gender': gender,
      'occupation': occupation,
      'marital_status': maritalStatus,
      'emergency_contact_name': emergencyContactName,
      'emergency_contact_phone': emergencyContactPhone,
      'emergency_contact_relation': emergencyContactRelation,
      'insurance_provider': insuranceProvider,
      'insurance_number': insuranceNumber,
      'notes': notes,
    };
  }

  /// Create a copy with updated fields
  MedicalHistory copyWith({
    String? userId,
    List<String>? chronicDiseases,
    List<String>? allergies,
    List<String>? currentMedications,
    double? height,
    double? weight,
    String? bloodType,
    String? gender,
    String? occupation,
    String? maritalStatus,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? emergencyContactRelation,
    String? insuranceProvider,
    String? insuranceNumber,
    String? notes,
  }) {
    return MedicalHistory(
      userId: userId ?? this.userId,
      chronicDiseases: chronicDiseases ?? this.chronicDiseases,
      allergies: allergies ?? this.allergies,
      currentMedications: currentMedications ?? this.currentMedications,
      height: height ?? this.height,
      weight: weight ?? this.weight,
      bloodType: bloodType ?? this.bloodType,
      gender: gender ?? this.gender,
      occupation: occupation ?? this.occupation,
      maritalStatus: maritalStatus ?? this.maritalStatus,
      emergencyContactName: emergencyContactName ?? this.emergencyContactName,
      emergencyContactPhone: emergencyContactPhone ?? this.emergencyContactPhone,
      emergencyContactRelation: emergencyContactRelation ?? this.emergencyContactRelation,
      insuranceProvider: insuranceProvider ?? this.insuranceProvider,
      insuranceNumber: insuranceNumber ?? this.insuranceNumber,
      notes: notes ?? this.notes,
    );
  }

  /// Calculate BMI
  double? get bmi {
    if (height == null || weight == null || height! <= 0) return null;
    final heightInMeters = height! / 100;
    return weight! / (heightInMeters * heightInMeters);
  }

  /// Get BMI category
  String? get bmiCategory {
    final bmiValue = bmi;
    if (bmiValue == null) return null;

    if (bmiValue < 18.5) return 'نقص في الوزن';
    if (bmiValue < 25) return 'وزن طبيعي';
    if (bmiValue < 30) return 'زيادة في الوزن';
    return 'سمنة';
  }

  @override
  String toString() {
    return 'MedicalHistory(userId: $userId, height: $height, weight: $weight, bloodType: $bloodType, occupation: $occupation)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MedicalHistory &&
        other.userId == userId &&
        other.chronicDiseases.length == chronicDiseases.length &&
        other.allergies.length == allergies.length &&
        other.currentMedications.length == currentMedications.length &&
        other.occupation == occupation &&
        other.maritalStatus == maritalStatus &&
        other.emergencyContactName == emergencyContactName &&
        other.emergencyContactPhone == emergencyContactPhone &&
        other.emergencyContactRelation == emergencyContactRelation &&
        other.insuranceProvider == insuranceProvider &&
        other.insuranceNumber == insuranceNumber &&
        other.notes == notes;
  }

  @override
  int get hashCode {
    return userId.hashCode ^
        chronicDiseases.length.hashCode ^
        allergies.length.hashCode ^
        currentMedications.length.hashCode ^
        occupation.hashCode ^
        maritalStatus.hashCode ^
        emergencyContactName.hashCode ^
        emergencyContactPhone.hashCode ^
        emergencyContactRelation.hashCode ^
        insuranceProvider.hashCode ^
        insuranceNumber.hashCode ^
        notes.hashCode;
  }
}
