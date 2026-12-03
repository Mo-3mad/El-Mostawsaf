import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/medical_history.dart';
import '../core/services/database_helper.dart';

/// Profile Provider for Medical History Management
///
/// Manages medical onboarding flow and profile state
class ProfileProvider with ChangeNotifier {
  final DatabaseHelper _databaseHelper = DatabaseHelper();

  MedicalHistory? _medicalHistory;
  bool _isLoading = false;
  String? _error;

  // Getters
  MedicalHistory? get medicalHistory => _medicalHistory;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasError => _error != null;
  bool get hasMedicalHistory => _medicalHistory != null;

  /// Load medical history from local storage first, then sync from backend
  Future<void> loadMedicalHistory(String userId) async {
    try {
      debugPrint('[Profile] Loading medical history for user: $userId');

      // 1. Load from local database FIRST for instant UI updates
      final localHistory = await _databaseHelper.getMedicalHistory(userId);
      if (localHistory != null) {
        _medicalHistory = localHistory;
        debugPrint('[Profile] ✅ Medical history loaded locally');
        notifyListeners(); // Instantly show data!
      } else {
        debugPrint('[Profile] No medical history found locally');
      }

      // 2. Fetch from backend to sync
      try {
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString('auth_token');
        if (token != null) {
          final dio = Dio(BaseOptions(
            baseUrl: 'https://el-mostawsaf-backend.vercel.app/api/',
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
            headers: {'Authorization': 'Bearer $token'},
          ));

          final response = await dio.get('patients/history');
          debugPrint('[Profile] GET response: ${response.statusCode} - ${response.data}');
          if (response.statusCode == 200 && response.data['success'] == true) {
            final data = response.data['data'];
            if (data != null && data['user_id'] != null) {
              final newHistory = MedicalHistory.fromJson(data);
              await _databaseHelper.insertMedicalHistory(newHistory);
              _medicalHistory = newHistory;
              debugPrint('[Profile] ✅ Medical history synced from backend');
              notifyListeners(); // Update UI with latest backend data
            }
          }
        }
      } catch (e) {
        debugPrint('[Profile] ⚠️ Failed to sync from backend: $e');
      }
    } catch (e) {
      debugPrint('[Profile] ❌ Error loading medical history: $e');
      _setError('فشل تحميل الملف الطبي: $e');
    }
  }

  /// Save medical history
  ///
  /// Flow:
  /// 1. Set loading state
  /// 2. Save to local SQLite
  /// 3. Send to backend API
  /// 4. Update state on success
  Future<bool> saveMedicalHistory(MedicalHistory history) async {
    _setLoading(true);
    _clearError();

    try {
      debugPrint('[Profile] Saving medical history...');

      // Step 1: Save to local SQLite
      await _databaseHelper.insertMedicalHistory(history);
      debugPrint('[Profile] ✅ Saved to local database');

      // Step 2: Send to backend
      try {
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString('auth_token');

        final dio = Dio(BaseOptions(
          baseUrl: 'https://el-mostawsaf-backend.vercel.app/api/',
          connectTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
          headers: token != null ? {'Authorization': 'Bearer $token'} : {},
        ));

        debugPrint('[Profile] Sending to backend payload: ${history.toJson()}');
        final response = await dio.post(
          'patients/history',
          data: history.toJson(),
        );
        debugPrint('[Profile] ✅ Sent to backend. Response: ${response.statusCode} - ${response.data}');
      } catch (e) {
        debugPrint(
            '[Profile] ⚠️ Backend sync failed (local save succeeded): $e');
        // Don't fail the whole operation if backend is down
        // Local save is the source of truth
      }

      // Step 3: Update state
      _medicalHistory = history;
      _setLoading(false);

      debugPrint('[Profile] ✅ Medical history saved successfully');
      return true;
    } catch (e) {
      debugPrint('[Profile] ❌ Error saving medical history: $e');
      _setError('فشل حفظ الملف الطبي: $e');
      _setLoading(false);
      return false;
    }
  }

  /// Update specific field in medical history
  Future<void> updateField(String userId, Map<String, dynamic> updates) async {
    if (_medicalHistory == null) {
      debugPrint('[Profile] No medical history to update');
      return;
    }

    try {
      final updatedHistory = _medicalHistory!.copyWith(
        userId: userId,
        height: updates['height'] as double?,
        weight: updates['weight'] as double?,
        bloodType: updates['bloodType'] as String?,
        chronicDiseases: updates['chronicDiseases'] as List<String>?,
        allergies: updates['allergies'] as List<String>?,
        currentMedications: updates['currentMedications'] as List<String>?,
      );

      await saveMedicalHistory(updatedHistory);
    } catch (e) {
      debugPrint('[Profile] Error updating field: $e');
      _setError('فشل تحديث البيانات: $e');
    }
  }

  /// Delete medical history
  Future<void> deleteMedicalHistory(String userId) async {
    try {
      await _databaseHelper.deleteMedicalHistory(userId);
      _medicalHistory = null;
      notifyListeners();
      debugPrint('[Profile] Medical history deleted');
    } catch (e) {
      debugPrint('[Profile] Error deleting medical history: $e');
      _setError('فشل حذف الملف الطبي: $e');
    }
  }

  /// Check if onboarding is complete
  bool isOnboardingComplete() {
    if (_medicalHistory == null) return false;

    // Consider complete if at least height, weight, and blood type are set
    return _medicalHistory!.height != null &&
        _medicalHistory!.weight != null &&
        _medicalHistory!.bloodType != null;
  }

  void clear() {
    _medicalHistory = null;
    _isLoading = false;
    _error = null;
    notifyListeners();
  }

  // ==================== Private Helpers ====================

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void _clearError() {
    _error = null;
  }
}
