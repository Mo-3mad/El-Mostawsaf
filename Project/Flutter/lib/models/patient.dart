/// Patient model representing a patient's personal and medical information
class PatientModel {
  final String uid; // Primary Key from Firebase Auth
  final String fullName;
  final String email;
  final String? phone;
  final int? age;
  final String? gender;
  final String? bloodType;

  PatientModel({
    required this.uid,
    required this.fullName,
    required this.email,
    this.phone,
    this.age,
    this.gender,
    this.bloodType,
  });

  /// Create PatientModel from map (database/json)
  factory PatientModel.fromMap(Map<String, dynamic> map) {
    return PatientModel(
      uid: map['uid'] as String,
      fullName: map['full_name'] as String,
      email: map['email'] as String,
      phone: map['phone'] as String?,
      age: map['age'] as int?,
      gender: map['gender'] as String?,
      bloodType: map['blood_type'] as String?,
    );
  }

  /// Convert PatientModel to map for database storage
  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'full_name': fullName,
      'email': email,
      'phone': phone,
      'age': age,
      'gender': gender,
      'blood_type': bloodType,
    };
  }

  /// Create PatientModel from JSON
  factory PatientModel.fromJson(Map<String, dynamic> json) {
    return PatientModel(
      uid: json['uid'] as String,
      fullName: json['fullName'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String?,
      age: json['age'] as int?,
      gender: json['gender'] as String?,
      bloodType: json['bloodType'] as String?,
    );
  }

  /// Convert PatientModel to JSON
  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'fullName': fullName,
      'email': email,
      'phone': phone,
      'age': age,
      'gender': gender,
      'bloodType': bloodType,
    };
  }

  /// Create a copy of the patient with updated values
  PatientModel copyWith({
    String? uid,
    String? fullName,
    String? email,
    String? phone,
    int? age,
    String? gender,
    String? bloodType,
  }) {
    return PatientModel(
      uid: uid ?? this.uid,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      bloodType: bloodType ?? this.bloodType,
    );
  }

  @override
  String toString() {
    return 'PatientModel(uid: $uid, fullName: $fullName, email: $email, phone: $phone, age: $age, gender: $gender, bloodType: $bloodType)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PatientModel && other.uid == uid;
  }

  @override
  int get hashCode => uid.hashCode;
}
