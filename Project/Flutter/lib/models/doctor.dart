class Doctor {
  final String? id;
  final String name;
  final String specialty;
  final DateTime? careerStartDate;
  final String imageUrl;
  final bool isAvailable;
  final double consultationFee;
  final String description;
  final String? clinicAddress;
  final String? bio;
  final List<String> languages;
  final String? education;
  final String? certifications;
  final int? totalPatients;
  final double? responseTime; // in hours
  final List<dynamic>? availableDays;
  final int? yearsOfExperience;

  Doctor({
    this.id,
    required this.name,
    required this.specialty,
    this.careerStartDate,
    required this.imageUrl,
    required this.isAvailable,
    required this.consultationFee,
    required this.description,
    this.clinicAddress,
    this.bio,
    this.languages = const ['English'],
    this.education,
    this.certifications,
    this.totalPatients,
    this.responseTime,
    this.availableDays,
    this.yearsOfExperience,
  });

  // ── Computed: years of experience from backend or fallback ──────────────────
  String get experience {
    if (yearsOfExperience != null) {
      if (yearsOfExperience! <= 0) return '< 1 year';
      return '$yearsOfExperience ${yearsOfExperience == 1 ? 'year' : 'years'}';
    }
    if (careerStartDate == null) return '';
    final now = DateTime.now();
    int years = now.year - careerStartDate!.year;
    if (now.month < careerStartDate!.month ||
        (now.month == careerStartDate!.month && now.day < careerStartDate!.day)) {
      years--;
    }
    if (years <= 0) return '< 1 year';
    return '$years ${years == 1 ? 'year' : 'years'}';
  }

  // Create from Map
  factory Doctor.fromMap(Map<String, dynamic> data) {
    return Doctor(
      id: data['id'],
      name: data['name'] ?? '',
      specialty: data['specialty'] ?? '',
      careerStartDate: data['career_start_date'] != null
          ? DateTime.tryParse(data['career_start_date'].toString())
          : null,
      imageUrl: data['imageUrl'] ?? '',
      isAvailable: data['isAvailable'] ?? false,
      consultationFee: double.tryParse(data['consultationFee']?.toString() ?? '') ?? 0.0,
      description: data['description'] ?? '',
      clinicAddress: data['clinic_address'],
      bio: data['bio'],
      languages: List<String>.from(data['languages'] ?? ['English']),
      education: data['education'],
      certifications: data['certifications'],
      totalPatients: data['totalPatients'],
      responseTime: data['responseTime'] != null ? double.tryParse(data['responseTime'].toString()) : null,
      availableDays: data['availableDays'],
      yearsOfExperience: data['yearsOfExperience'] != null ? int.tryParse(data['yearsOfExperience'].toString()) : null,
    );
  }

  // Create from API response (backend format)
  factory Doctor.fromApiMap(Map<String, dynamic> data) {
    return Doctor(
      id: data['id'],
      name: data['full_name'] ?? data['name'] ?? '',
      specialty: data['specialization'] ?? data['specialty'] ?? '',
      careerStartDate: data['career_start_date'] != null
          ? DateTime.tryParse(data['career_start_date'].toString())
          : null,
      imageUrl: data['profile_photo'] ?? data['profile_image_url'] ?? data['imageUrl'] ?? '',
      isAvailable: data['is_available'] ?? true,
      consultationFee: double.tryParse(data['consultation_fee']?.toString() ?? '') ?? 50.0,
      description: data['description'] ?? '',
      clinicAddress: data['clinic_address'],
      bio: data['bio'],
      languages: const ['English', 'Arabic'],
      education: data['education'],
      certifications: data['certifications'],
      totalPatients: data['total_patients'],
      responseTime: data['response_time'] != null ? double.tryParse(data['response_time'].toString()) : null,
      availableDays: data['available_days'],
      yearsOfExperience: data['years_of_experience'] != null ? int.tryParse(data['years_of_experience'].toString()) : null,
    );
  }

  // Convert to Map
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'specialty': specialty,
      'career_start_date': careerStartDate?.toIso8601String(),
      'imageUrl': imageUrl,
      'isAvailable': isAvailable,
      'consultationFee': consultationFee,
      'description': description,
      'clinic_address': clinicAddress,
      'bio': bio,
      'languages': languages,
      'education': education,
      'certifications': certifications,
      'totalPatients': totalPatients,
      'responseTime': responseTime,
      'availableDays': availableDays,
      'yearsOfExperience': yearsOfExperience,
    };
  }

  // Copy with new values
  Doctor copyWith({
    String? id,
    String? name,
    String? specialty,
    DateTime? careerStartDate,
    String? imageUrl,
    bool? isAvailable,
    double? consultationFee,
    String? description,
    String? clinicAddress,
    String? bio,
    List<String>? languages,
    String? education,
    String? certifications,
    int? totalPatients,
    double? responseTime,
    List<dynamic>? availableDays,
    int? yearsOfExperience,
  }) {
    return Doctor(
      id: id ?? this.id,
      name: name ?? this.name,
      specialty: specialty ?? this.specialty,
      careerStartDate: careerStartDate ?? this.careerStartDate,
      imageUrl: imageUrl ?? this.imageUrl,
      isAvailable: isAvailable ?? this.isAvailable,
      consultationFee: consultationFee ?? this.consultationFee,
      description: description ?? this.description,
      clinicAddress: clinicAddress ?? this.clinicAddress,
      bio: bio ?? this.bio,
      languages: languages ?? this.languages,
      education: education ?? this.education,
      certifications: certifications ?? this.certifications,
      totalPatients: totalPatients ?? this.totalPatients,
      responseTime: responseTime ?? this.responseTime,
      availableDays: availableDays ?? this.availableDays,
      yearsOfExperience: yearsOfExperience ?? this.yearsOfExperience,
    );
  }

  // Get formatted fee
  String get formattedFee {
    return '\$${consultationFee.toStringAsFixed(0)}';
  }

  // Get availability status
  String get availabilityStatus {
    if (isAvailable) {
      return 'Available';
    } else {
      return 'Busy';
    }
  }

  // Get availability color
  String get availabilityColor {
    return isAvailable ? '#4CAF50' : '#F44336';
  }

  // Get specialty icon
  String getSpecialtyIcon() {
    switch (specialty.toLowerCase()) {
      case 'cardiology':
        return '❤️';
      case 'general medicine':
        return '🩺';
      case 'pediatrics':
        return '👶';
      case 'dermatology':
        return '🧴';
      case 'neurology':
        return '🧠';
      case 'orthopedics':
        return '🦴';
      case 'psychiatry':
        return '🧘';
      case 'gynecology':
        return '👩';
      case 'oncology':
        return '🎗️';
      case 'endocrinology':
        return '🩸';
      default:
        return '👨‍⚕️';
    }
  }

  // Get response time text
  String get responseTimeText {
    if (responseTime == null) return 'N/A';
    if (responseTime! < 1) {
      return '${(responseTime! * 60).round()} min';
    } else if (responseTime! < 24) {
      return '${responseTime!.toStringAsFixed(1)} hours';
    } else {
      return '${(responseTime! / 24).toStringAsFixed(1)} days';
    }
  }

  // Check if doctor matches search query
  bool matchesSearch(String query) {
    final searchQuery = query.toLowerCase();
    return name.toLowerCase().contains(searchQuery) ||
        specialty.toLowerCase().contains(searchQuery) ||
        description.toLowerCase().contains(searchQuery);
  }

  @override
  String toString() {
    return 'Doctor(id: $id, name: $name, specialty: $specialty, experience: $experience, isAvailable: $isAvailable)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Doctor && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
