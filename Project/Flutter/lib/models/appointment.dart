// TODO: Uncomment when implementing Firebase functionality
// import 'package:cloud_firestore/cloud_firestore.dart';

class Appointment {
  final String? id;
  final String userId;
  final String doctorId;
  final String doctorName;
  final String doctorSpecialty;
  final String doctorImageUrl;
  final DateTime appointmentDate;
  final String timeSlot;
  final String status; // pending, confirmed, completed, cancelled
  final String type; // disclosure, consultation
  final String? notes;
  final String? symptoms;
  final String? diagnosis;
  final String? prescription;
  final double consultationFee;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Appointment({
    this.id,
    required this.userId,
    required this.doctorId,
    required this.doctorName,
    required this.doctorSpecialty,
    required this.doctorImageUrl,
    required this.appointmentDate,
    required this.timeSlot,
    this.status = 'pending',
    this.type = 'disclosure',
    this.notes,
    this.symptoms,
    this.diagnosis,
    this.prescription,
    required this.consultationFee,
    required this.createdAt,
    this.updatedAt,
  });

  // Create from Firestore document - Mock implementation
  // TODO: Uncomment when implementing Firebase functionality
  // factory Appointment.fromFirestore(DocumentSnapshot doc) {
  //   final data = doc.data() as Map<String, dynamic>;
  //   return Appointment(
  //     id: doc.id,
  //     userId: data['userId'] ?? '',
  //     doctorId: data['doctorId'] ?? '',
  //     doctorName: data['doctorName'] ?? '',
  //     doctorSpecialty: data['doctorSpecialty'] ?? '',
  //     doctorImageUrl: data['doctorImageUrl'] ?? '',
  //     appointmentDate: (data['appointmentDate'] as Timestamp).toDate(),
  //     timeSlot: data['timeSlot'] ?? '',
  //     status: data['status'] ?? 'pending',
  //     notes: data['notes'],
  //     symptoms: data['symptoms'],
  //     diagnosis: data['diagnosis'],
  //     prescription: data['prescription'],
  //     consultationFee: (data['consultationFee'] ?? 0).toDouble(),
  //     createdAt: (data['createdAt'] as Timestamp).toDate(),
  //     updatedAt: data['updatedAt'] != null
  //         ? (data['updatedAt'] as Timestamp).toDate()
  //         : null,
  //   );
  // }

  // Create from Map
  factory Appointment.fromMap(Map<String, dynamic> data) {
    return Appointment(
      id: data['id'],
      userId: data['userId'] ?? '',
      doctorId: data['doctorId'] ?? '',
      doctorName: data['doctorName'] ?? '',
      doctorSpecialty: data['doctorSpecialty'] ?? '',
      doctorImageUrl: data['doctorImageUrl'] ?? '',
      appointmentDate: DateTime.parse(data['appointmentDate']).toLocal(),
      timeSlot: data['timeSlot'] ?? '',
      status: data['status'] ?? 'pending',
      type: data['type'] ?? 'disclosure',
      notes: data['notes'],
      symptoms: data['symptoms'],
      diagnosis: data['diagnosis'],
      prescription: data['prescription'],
      consultationFee: (data['consultationFee'] ?? 0).toDouble(),
      createdAt: DateTime.parse(data['createdAt']).toLocal(),
      updatedAt:
          data['updatedAt'] != null ? DateTime.parse(data['updatedAt']).toLocal() : null,
    );
  }

  // Create from API response (backend format)
  factory Appointment.fromApiMap(Map<String, dynamic> data) {
    return Appointment(
      id: data['id']?.toString(),
      userId: data['patient_id'] ?? '',
      doctorId: data['doctor_id'] ?? '',
      doctorName: data['doctor_name'] ?? 'Doctor',
      doctorSpecialty: data['specialty'] ?? 'General',
      doctorImageUrl: data['doctor_image_url'] ?? '',
      appointmentDate: DateTime.parse(data['appointment_time']).toLocal(),
      timeSlot: _extractTimeFromDateTime(data['appointment_time']),
      status: data['status'] ?? 'scheduled',
      type: data['appointment_type'] ?? 'disclosure',
      notes: data['notes'],
      symptoms: data['symptoms'],
      diagnosis: data['diagnosis'],
      prescription: data['prescription'],
      consultationFee: (data['consultation_fee'] ?? 50.0).toDouble(),
      createdAt: DateTime.parse(
          data['created_at'] ?? DateTime.now().toIso8601String()).toLocal(),
      updatedAt: data['updated_at'] != null
          ? DateTime.parse(data['updated_at']).toLocal()
          : null,
    );
  }

  // Helper method to extract time from datetime string
  static String _extractTimeFromDateTime(String dateTimeStr) {
    try {
      final dateTime = DateTime.parse(dateTimeStr).toLocal();
      final hour = dateTime.hour;
      final minute = dateTime.minute.toString().padLeft(2, '0');
      final period = hour >= 12 ? 'PM' : 'AM';
      final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
      return '$displayHour:$minute $period';
    } catch (e) {
      return 'Unknown';
    }
  }

  // Convert to Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'doctorId': doctorId,
      'doctorName': doctorName,
      'doctorSpecialty': doctorSpecialty,
      'doctorImageUrl': doctorImageUrl,
      // TODO: Uncomment when implementing Firebase functionality
      // 'appointmentDate': Timestamp.fromDate(appointmentDate),
      'appointmentDate': appointmentDate.toIso8601String(),
      'timeSlot': timeSlot,
      'status': status,
      'type': type,
      'notes': notes,
      'symptoms': symptoms,
      'diagnosis': diagnosis,
      'prescription': prescription,
      'consultationFee': consultationFee,
      // TODO: Uncomment when implementing Firebase functionality
      // 'createdAt': Timestamp.fromDate(createdAt),
      // 'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  // Copy with new values
  Appointment copyWith({
    String? id,
    String? userId,
    String? doctorId,
    String? doctorName,
    String? doctorSpecialty,
    String? doctorImageUrl,
    DateTime? appointmentDate,
    String? timeSlot,
    String? status,
    String? type,
    String? notes,
    String? symptoms,
    String? diagnosis,
    String? prescription,
    double? consultationFee,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Appointment(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      doctorId: doctorId ?? this.doctorId,
      doctorName: doctorName ?? this.doctorName,
      doctorSpecialty: doctorSpecialty ?? this.doctorSpecialty,
      doctorImageUrl: doctorImageUrl ?? this.doctorImageUrl,
      appointmentDate: appointmentDate ?? this.appointmentDate,
      timeSlot: timeSlot ?? this.timeSlot,
      status: status ?? this.status,
      type: type ?? this.type,
      notes: notes ?? this.notes,
      symptoms: symptoms ?? this.symptoms,
      diagnosis: diagnosis ?? this.diagnosis,
      prescription: prescription ?? this.prescription,
      consultationFee: consultationFee ?? this.consultationFee,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // Get status color
  String getStatusColor() {
    switch (status.toLowerCase()) {
      case 'pending':
        return '#FFA726'; // Orange
      case 'confirmed':
      case 'scheduled':
        return '#42A5F5'; // Blue
      case 'completed':
        return '#66BB6A'; // Green
      case 'cancelled':
        return '#EF5350'; // Red
      case 'ignored':
        return '#9E9E9E'; // Grey
      default:
        return '#9E9E9E'; // Grey
    }
  }

  // Get status text
  String getStatusText() {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Pending Confirmation';
      case 'confirmed':
        return 'Confirmed';
      case 'scheduled':
        return 'Scheduled';
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      case 'ignored':
        return 'Ignored (Missed)';
      default:
        return 'Unknown';
    }
  }

  // Check if appointment is upcoming
  bool get isUpcoming {
    return appointmentDate.isAfter(DateTime.now()) &&
        status.toLowerCase() != 'cancelled';
  }

  // Check if appointment is today
  bool get isToday {
    final now = DateTime.now();
    return appointmentDate.year == now.year &&
        appointmentDate.month == now.month &&
        appointmentDate.day == now.day;
  }

  // Get formatted date string
  String get formattedDate {
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${appointmentDate.day} ${months[appointmentDate.month - 1]} ${appointmentDate.year}';
  }

  // Get formatted time string
  String get formattedTime {
    final hour = appointmentDate.hour;
    final minute = appointmentDate.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    return '$displayHour:$minute $period';
  }

  @override
  String toString() {
    return 'Appointment(id: $id, doctorName: $doctorName, appointmentDate: $appointmentDate, status: $status)';
  }
}
