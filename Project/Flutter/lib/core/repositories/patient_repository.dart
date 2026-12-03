import 'package:flutter/foundation.dart';
import '../../models/patient.dart';
import '../services/database_helper.dart';

/// Repository pattern implementation for patient data management
/// Handles both local SQLite storage and future API synchronization
class PatientRepository {
  final DatabaseHelper _databaseHelper;

  PatientRepository({DatabaseHelper? databaseHelper})
      : _databaseHelper = databaseHelper ?? DatabaseHelper();

  /// Create a new patient profile
  ///
  /// This method:
  /// 1. Saves the patient data to local SQLite database
  /// 2. Attempts to synchronize with backend API (placeholder for now)
  ///
  /// [patient] The patient model to be saved
  Future<void> createPatientProfile(PatientModel patient) async {
    try {
      // Step 1: Save to local database immediately
      await _databaseHelper.insertPatient(patient);
      debugPrint(
          '✅ Patient profile saved locally: ${patient.fullName} (${patient.uid})');

      // Step 2: Attempt to sync with backend (placeholder)
      await _syncToBackend(patient);
    } catch (e) {
      // If local save fails, rethrow the error
      debugPrint('❌ Failed to create patient profile: $e');
      rethrow;
    }
  }

  /// Get patient by UID
  Future<PatientModel?> getPatientByUid(String uid) async {
    try {
      final patient = await _databaseHelper.getPatientByUid(uid);
      if (patient != null) {
        debugPrint('✅ Retrieved patient: ${patient.fullName}');
        return patient;
      }
      debugPrint('⚠️ Patient not found with UID: $uid');
      return null;
    } catch (e) {
      debugPrint('❌ Error retrieving patient: $e');
      rethrow;
    }
  }

  /// Get patient by email
  Future<PatientModel?> getPatientByEmail(String email) async {
    try {
      final patient = await _databaseHelper.getPatientByEmail(email);
      if (patient != null) {
        debugPrint('✅ Retrieved patient by email: ${patient.email}');
        return patient;
      }
      debugPrint('⚠️ Patient not found with email: $email');
      return null;
    } catch (e) {
      debugPrint('❌ Error retrieving patient by email: $e');
      rethrow;
    }
  }

  /// Get all patients (for admin purposes)
  Future<List<PatientModel>> getAllPatients() async {
    try {
      final patients = await _databaseHelper.getAllPatients();
      debugPrint('✅ Retrieved ${patients.length} patients from local database');
      return patients;
    } catch (e) {
      debugPrint('❌ Error retrieving all patients: $e');
      rethrow;
    }
  }

  /// Update existing patient profile
  Future<void> updatePatientProfile(PatientModel patient) async {
    try {
      final rowsAffected = await _databaseHelper.updatePatient(patient);
      if (rowsAffected > 0) {
        debugPrint('✅ Patient profile updated: ${patient.fullName}');

        // Also sync the update to backend
        await _syncToBackend(patient);
      } else {
        debugPrint('⚠️ No patient found to update with UID: ${patient.uid}');
      }
    } catch (e) {
      debugPrint('❌ Error updating patient profile: $e');
      rethrow;
    }
  }

  /// Delete patient profile
  Future<void> deletePatientProfile(String uid) async {
    try {
      final rowsAffected = await _databaseHelper.deletePatient(uid);
      if (rowsAffected > 0) {
        debugPrint('✅ Patient profile deleted with UID: $uid');
      } else {
        debugPrint('⚠️ No patient found to delete with UID: $uid');
      }
    } catch (e) {
      debugPrint('❌ Error deleting patient profile: $e');
      rethrow;
    }
  }

  /// Check if patient exists locally
  Future<bool> patientExists(String uid) async {
    try {
      final exists = await _databaseHelper.patientExists(uid);
      debugPrint(
          '${exists ? "✅" : "❌"} Patient ${exists ? "exists" : "does not exist"} with UID: $uid');
      return exists;
    } catch (e) {
      debugPrint('❌ Error checking patient existence: $e');
      rethrow;
    }
  }

  /// Get total count of patients
  Future<int> getPatientsCount() async {
    try {
      final count = await _databaseHelper.getPatientsCount();
      debugPrint('📊 Total patients in local database: $count');
      return count;
    } catch (e) {
      debugPrint('❌ Error getting patients count: $e');
      rethrow;
    }
  }

  /// Private method to synchronize patient data with backend API
  ///
  /// This is a placeholder method that simulates API integration.
  /// Once the Python backend is ready, replace this code with actual
  /// HTTP/Dio request to /api/patients endpoint.
  ///
  /// [patient] The patient data to be synchronized
  Future<void> _syncToBackend(PatientModel patient) async {
    try {
      // TODO: API INTEGRATION
      // Once the Python Backend is ready, replace this code with Dio/Http post request to /api/patients
      // Example implementation when backend is ready:
      /*
      final dio = Dio();
      final response = await dio.post(
        'https://your-backend-url.com/api/patients',
        data: patient.toJson(),
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer YOUR_AUTH_TOKEN',
          },
        ),
      );
      
      if (response.statusCode == 201) {
        debugPrint('✅ Patient synced to backend successfully');
      } else {
        debugPrint('⚠️ Backend sync returned status: ${response.statusCode}');
      }
      */

      // Current mock implementation
      debugPrint('🔄 Mocking API call: Patient sent to backend');
      debugPrint('   Patient Data: ${patient.toJson()}');

      // Simulate network delay
      await Future.delayed(const Duration(seconds: 1));

      debugPrint('✅ Mock API call completed successfully');
    } catch (e) {
      // Log the error but don't fail the local operation
      debugPrint('⚠️ Backend sync failed (continuing with local data): $e');
      // In production, you might want to queue this for retry later
    }
  }

  /// Clear all local patient data (for testing/debugging)
  Future<void> clearAllLocalData() async {
    try {
      final count = await _databaseHelper.clearAllPatients();
      debugPrint('🧹 Cleared $count patients from local database');
    } catch (e) {
      debugPrint('❌ Error clearing local data: $e');
      rethrow;
    }
  }
}
