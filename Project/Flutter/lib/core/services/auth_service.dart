import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../models/patient.dart' as models;
import '../repositories/patient_repository.dart';
import 'api_service.dart';

// Custom exception for authentication errors
class AuthException implements Exception {
  final String message;
  final String arabicMessage;

  AuthException(this.message, this.arabicMessage);

  @override
  String toString() => arabicMessage;
}

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;

  late final Dio _dio;
  final PatientRepository _patientRepository = PatientRepository();

  AuthService._internal() {
    _dio = Dio(BaseOptions(
      baseUrl: 'https://el-mostawsaf-backend.vercel.app/api/',
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'Content-Type': 'application/json'},
    ));

    _dio.interceptors.add(LogInterceptor(
      request: true,
      requestBody: true,
      responseBody: true,
      error: true,
    ));
  }

  /// Initialize Registration (Sends OTP)
  Future<Map<String, dynamic>> initRegistrationViaApi({
    required String email,
    required String phone,
  }) async {
    try {
      final response = await _dio.post('auth/register-init', data: {
        'email': email.trim().toLowerCase(),
        'phone': phone,
      });

      final data = response.data;
      if (data['success'] == true) {
        return Map<String, dynamic>.from(data['data'] ?? data);
      }
      throw AuthException(
          'Registration Init Failed', data['message'] ?? 'فشل إرسال رمز التحقق');
    } on DioException catch (e) {
      String msg = 'خطأ في الشبكة';
      if (e.response?.data is Map) {
        msg = e.response?.data['message'] ?? msg;
      } else if (e.response?.data is String &&
          (e.response?.data as String).isNotEmpty) {
        msg = e.response?.data as String;
      }
      throw AuthException('Network Error', msg);
    }
  }

  /// Registration via Vercel Backend
  Future<Map<String, dynamic>> registerViaApi({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    String role = 'patient',
    bool rememberMe = false,
    String? profilePhoto,
    required String otp,
  }) async {
    try {
      final response = await _dio.post('auth/register', data: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'full_name': fullName,
        'phone': phone,
        'role': role,
        'otp': otp,
        if (profilePhoto != null) 'profile_photo': profilePhoto,
      });

      final data = response.data;
      if (data['success'] == true) {
        // Support both nested data map or root-level format
        final responseData =
            (data['data'] != null && data['data'] is Map) ? data['data'] : data;
        final userData = responseData['user'] ?? {};
        final token = responseData['token'] ?? '';

        // Try to find the name in various common fields
        final nameResult = userData['full_name'] ??
            userData['name'] ??
            userData['fullName'] ??
            userData['displayName'] ??
            fullName; // Use the one provided during registration as fallback

        // Store tokens & user info
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', token.toString());
        await ApiService.saveAuthToken(token.toString());
        await prefs.setBool('remember_me', rememberMe);
        await prefs.setString(
            'current_user_id', (userData['id'] ?? '').toString());
        await prefs.setString(
            'user_email', (userData['email'] ?? '').toString());
        await prefs.setString('user_name', nameResult.toString());

        final dob = userData['date_of_birth'] ?? userData['dateOfBirth'] ?? userData['birthday'];
        if (dob != null) {
          await prefs.setString('user_dob', dob.toString());
        }
        final age = userData['age'];
        if (age != null) {
          await prefs.setInt('user_age', int.tryParse(age.toString()) ?? 0);
        }
        final phoneStr = userData['phone'];
        if (phoneStr != null) {
          await prefs.setString('user_phone', phoneStr.toString());
        }
        final profilePhoto = userData['profile_photo'];
        if (profilePhoto != null) {
          await prefs.setString('user_profile_photo', profilePhoto.toString());
        }
        final is2fa = userData['is_2fa_enabled'];
        if (is2fa != null) {
          await prefs.setBool('user_is_2fa_enabled', is2fa == true || is2fa == 'true' || is2fa == 1);
        }

        // Sync to local SQLite with null safety
        await _patientRepository.createPatientProfile(models.PatientModel(
          uid: (userData['id'] ?? '').toString(),
          fullName: nameResult.toString(),
          email: (userData['email'] ?? '').toString(),
          phone: (userData['phone'] ?? '').toString(),
          age: int.tryParse((age ?? '').toString()),
        ));

        return Map<String, dynamic>.from(responseData);
      }
      throw AuthException(
          'Registration Failed', data['message'] ?? 'فشل التسجيل');
    } on DioException catch (e) {
      String msg = 'خطأ في الشبكة';
      if (e.response?.data is Map) {
        msg = e.response?.data['message'] ?? msg;
      } else if (e.response?.data is String &&
          (e.response?.data as String).isNotEmpty) {
        msg = e.response?.data as String;
      }
      throw AuthException('Network Error', msg);
    }
  }

  /// Login via Vercel Backend
  Future<Map<String, dynamic>> signInViaApi({
    required String email,
    required String password,
    bool rememberMe = false,
  }) async {
    try {
      final response = await _dio.post('auth/login', data: {
        'email': email.trim().toLowerCase(),
        'password': password,
      });

      final data = response.data;
      if (data['success'] == true) {
        // Support both nested data map or root-level format
        final responseData =
            (data['data'] != null && data['data'] is Map) ? data['data'] : data;
        if (responseData['requires_2fa'] == true) {
          return Map<String, dynamic>.from(responseData);
        }

        final userData = responseData['user'] ?? {};
        final token = responseData['token'] ?? '';

        await _saveUserSession(userData, token, rememberMe);

        return Map<String, dynamic>.from(responseData);
      }
      throw AuthException(
          'Login Failed', data['message'] ?? 'البريد أو كلمة المرور غير صحيحة');
    } on DioException catch (e) {
      String msg = 'البريد أو كلمة المرور غير صحيحة';
      if (e.response?.data is Map) {
        msg = e.response?.data['message'] ?? msg;
      } else if (e.response?.data is String &&
          (e.response?.data as String).isNotEmpty) {
        msg = e.response?.data as String;
      }
      throw AuthException('Login Error', msg);
    }
  }

  Future<Map<String, dynamic>> verifyLogin2FaViaApi({
    required String email,
    required String otp,
    bool rememberMe = false,
  }) async {
    try {
      final response = await _dio.post('auth/verify-login', data: {
        'email': email.trim().toLowerCase(),
        'otp': otp,
      });

      final data = response.data;
      if (data['success'] == true) {
        final responseData =
            (data['data'] != null && data['data'] is Map) ? data['data'] : data;
        final userData = responseData['user'] ?? {};
        final token = responseData['token'] ?? '';

        await _saveUserSession(userData, token, rememberMe);

        return Map<String, dynamic>.from(responseData);
      }
      throw AuthException(
          'Verification Failed', data['message'] ?? 'رمز التحقق غير صحيح');
    } on DioException catch (e) {
      String msg = 'رمز التحقق غير صحيح';
      if (e.response?.data is Map) {
        msg = e.response?.data['message'] ?? msg;
      } else if (e.response?.data is String &&
          (e.response?.data as String).isNotEmpty) {
        msg = e.response?.data as String;
      }
      throw AuthException('Verification Error', msg);
    }
  }

  Future<void> _saveUserSession(Map userData, String token, bool rememberMe) async {
    final name = userData['full_name'] ??
        userData['name'] ??
        userData['fullName'] ??
        userData['displayName'] ??
        'User';

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token.toString());
    await ApiService.saveAuthToken(token.toString());
    await prefs.setBool('remember_me', rememberMe);
    await prefs.setString(
        'current_user_id', (userData['id'] ?? '').toString());
    await prefs.setString(
        'user_email', (userData['email'] ?? '').toString());
    await prefs.setString('user_name', name.toString());

    final dob = userData['date_of_birth'] ?? userData['dateOfBirth'] ?? userData['birthday'];
    if (dob != null) {
      await prefs.setString('user_dob', dob.toString());
    }
    final age = userData['age'];
    if (age != null) {
      await prefs.setInt('user_age', int.tryParse(age.toString()) ?? 0);
    }
    final phoneStr = userData['phone'];
    if (phoneStr != null) {
      await prefs.setString('user_phone', phoneStr.toString());
    }
    final profilePhoto = userData['profile_photo'];
    if (profilePhoto != null) {
      await prefs.setString('user_profile_photo', profilePhoto.toString());
    }
    final is2fa = userData['is_2fa_enabled'];
    if (is2fa != null) {
      await prefs.setBool('user_is_2fa_enabled', is2fa == true || is2fa == 'true' || is2fa == 1);
    }

    // Sync to local SQLite with null safety
    await _patientRepository.createPatientProfile(models.PatientModel(
      uid: (userData['id'] ?? '').toString(),
      fullName: name.toString(),
      email: (userData['email'] ?? '').toString(),
      phone: (userData['phone'] ?? '').toString(),
      age: int.tryParse((age ?? '').toString()),
    ));
  }

  Future<Map<String, dynamic>> toggle2FaViaApi(bool enable) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null) {
        throw AuthException('Unauthorized', 'يرجى تسجيل الدخول أولاً');
      }

      final response = await _dio.post('auth/toggle-2fa', 
        data: {
          'is_2fa_enabled': enable,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      final data = response.data;
      if (data['success'] == true) {
        return Map<String, dynamic>.from(data['data'] ?? data);
      }
      throw AuthException(
          'Toggle 2FA Failed', data['message'] ?? 'فشل في تحديث إعدادات التحقق بخطوتين');
    } on DioException catch (e) {
      String msg = 'خطأ في الشبكة';
      if (e.response?.data is Map) {
        msg = e.response?.data['message'] ?? msg;
      } else if (e.response?.data is String &&
          (e.response?.data as String).isNotEmpty) {
        msg = e.response?.data as String;
      }
      throw AuthException('Network Error', msg);
    }
  }

  Future<void> send2FASetupOtpViaApi() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null) {
        throw AuthException('Unauthorized', 'يرجى تسجيل الدخول أولاً');
      }

      final response = await _dio.post('auth/send-2fa-setup-otp',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      final data = response.data;
      if (data['success'] != true) {
        throw AuthException('Failed', data['message'] ?? 'فشل في إرسال الرمز');
      }
    } on DioException catch (e) {
      String msg = 'فشل في إرسال الرمز';
      if (e.response?.data is Map) {
        msg = e.response?.data['message'] ?? msg;
      }
      throw AuthException('OTP Error', msg);
    }
  }

  Future<void> verify2FASetupOtpViaApi(String otp) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null) {
        throw AuthException('Unauthorized', 'يرجى تسجيل الدخول أولاً');
      }

      final response = await _dio.post('auth/verify-2fa-setup-otp',
        data: {'otp': otp},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      final data = response.data;
      if (data['success'] != true) {
        throw AuthException('Failed', data['message'] ?? 'رمز غير صحيح');
      }
    } on DioException catch (e) {
      String msg = 'رمز غير صحيح';
      if (e.response?.data is Map) {
        msg = e.response?.data['message'] ?? msg;
      }
      throw AuthException('OTP Error', msg);
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Save global app settings
    final themeMode = prefs.getString('themeMode');
    final languageCode = prefs.getString('language_code');
    final savedBleId = prefs.getString('saved_ble_device_id');
    final savedBleName = prefs.getString('saved_ble_device_name');
    
    // Clear all cached data to prevent data leaks between users
    await prefs.clear();
    
    // Restore global app settings
    if (themeMode != null) await prefs.setString('themeMode', themeMode);
    if (languageCode != null) await prefs.setString('language_code', languageCode);
    if (savedBleId != null) await prefs.setString('saved_ble_device_id', savedBleId);
    if (savedBleName != null) await prefs.setString('saved_ble_device_name', savedBleName);
    
    await ApiService.deleteAuthToken();
  }

  Future<bool> isAuthenticated() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    return token != null && token.isNotEmpty;
  }

  /// Refresh user profile from API
  Future<void> refreshProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null) return;

      final response = await _dio.get('auth/me',
          options: Options(headers: {'Authorization': 'Bearer $token'}));

      if (response.data['success'] == true) {
        final userData =
            response.data['data']['user'] ?? response.data['data'] ?? {};

        final name = userData['full_name'] ??
            userData['name'] ??
            userData['fullName'] ??
            userData['displayName'] ??
            prefs.getString('user_name') ??
            'User';

        await prefs.setString('user_name', name.toString());
        await prefs.setString(
            'user_email',
            (userData['email'] ?? prefs.getString('user_email') ?? '')
                .toString());

        final userId = userData['id'] ?? userData['userId'] ?? prefs.getString('current_user_id');
        if (userId != null) {
          await prefs.setString('current_user_id', userId.toString());
        }

        // Also ensure token is saved to secure storage
        await ApiService.saveAuthToken(token.toString());

        final dob = userData['date_of_birth'] ?? userData['dateOfBirth'] ?? userData['birthday'];
        if (dob != null) {
          await prefs.setString('user_dob', dob.toString());
        }
        final age = userData['age'];
        if (age != null) {
          await prefs.setInt('user_age', int.tryParse(age.toString()) ?? 0);
        }
        final phoneStr = userData['phone'];
        if (phoneStr != null) {
          await prefs.setString('user_phone', phoneStr.toString());
        }
        final photoStr = userData['profile_photo'];
        if (photoStr != null) {
          await prefs.setString('user_profile_photo', photoStr.toString());
        }
        final is2fa = userData['is_2fa_enabled'];
        if (is2fa != null) {
          await prefs.setBool('user_is_2fa_enabled', is2fa == true || is2fa == 'true' || is2fa == 1);
        }
      }
    } catch (e) {
      debugPrint('Error refreshing profile: $e');
    }
  }

  /// Update user profile details (such as date_of_birth, full_name, phone) on the backend
  Future<Map<String, dynamic>> updateProfileViaApi(Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null) {
        throw AuthException('Unauthorized', 'يرجى تسجيل الدخول أولاً');
      }

      // Map Flutter keys to backend expectation
      final body = <String, dynamic>{};
      if (data.containsKey('full_name')) {
        body['full_name'] = data['full_name'];
      } else if (data.containsKey('fullName')) {
        body['full_name'] = data['fullName'];
      }

      if (data.containsKey('phone')) {
        body['phone'] = data['phone'];
      }

      if (data.containsKey('date_of_birth')) {
        body['date_of_birth'] = data['date_of_birth'];
      } else if (data.containsKey('dateOfBirth')) {
        body['date_of_birth'] = data['dateOfBirth'];
      } else if (data.containsKey('birthday')) {
        body['date_of_birth'] = data['birthday'];
      }
      
      if (data.containsKey('profile_photo')) {
        body['profile_photo'] = data['profile_photo'];
      }

      final response = await _dio.put('settings/profile',
          data: body,
          options: Options(headers: {'Authorization': 'Bearer $token'}));

      final responseData = response.data;
      if (responseData['success'] == true) {
        final updatedData = responseData['data'] ?? {};
        
        // Update local SharedPreferences
        final name = updatedData['full_name'] ?? updatedData['name'];
        if (name != null) {
          await prefs.setString('user_name', name.toString());
        }

        final dob = updatedData['date_of_birth'];
        if (dob != null) {
          await prefs.setString('user_dob', dob.toString());
        }
        
        final phoneStr = updatedData['phone'];
        if (phoneStr != null) {
          await prefs.setString('user_phone', phoneStr.toString());
        }
        
        final photoStr = updatedData['profile_photo'];
        if (photoStr != null) {
          await prefs.setString('user_profile_photo', photoStr.toString());
        }

        return Map<String, dynamic>.from(updatedData);
      }
      throw AuthException(
          'Profile Update Failed', responseData['message'] ?? 'فشل تحديث البيانات الشخصية');
    } on DioException catch (e) {
      String msg = 'فشل تحديث البيانات الشخصية';
      if (e.response?.data is Map) {
        msg = e.response?.data['message'] ?? msg;
      }
      throw AuthException('Network Error', msg);
    }
  }

  Future<Map<String, dynamic>?> getUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_name');
    return {
      'fullName': name,
      'full_name': name,
      'email': prefs.getString('user_email'),
      'id': prefs.getString('current_user_id'),
      'date_of_birth': prefs.getString('user_dob'),
      'age': prefs.getInt('user_age'),
      'phone': prefs.getString('user_phone'),
      'profile_photo': prefs.getString('user_profile_photo'),
      'is_2fa_enabled': prefs.getBool('user_is_2fa_enabled') ?? false,
    };
  }

  Future<void> forgotPassword(String email) async {
    try {
      final response = await _dio.post('auth/forgot-password', data: {'email': email.trim().toLowerCase()});
      if (response.data['success'] != true) {
        throw AuthException('Failed', response.data['message'] ?? 'حدث خطأ غير متوقع');
      }
    } on DioException catch (e) {
      String msg = 'حدث خطأ في الاتصال بالخادم';
      if (e.response?.data is Map) {
        msg = e.response?.data['message'] ?? msg;
      }
      throw AuthException('Network Error', msg);
    }
  }

  Future<void> verifyOtp(String email, String otp) async {
    try {
      final response = await _dio.post('auth/verify-otp', data: {'email': email.trim().toLowerCase(), 'otp': otp});
      if (response.data['success'] != true) {
        throw AuthException('Failed', response.data['message'] ?? 'رمز التحقق غير صحيح');
      }
    } on DioException catch (e) {
      String msg = 'رمز التحقق غير صحيح';
      if (e.response?.data is Map) {
        msg = e.response?.data['message'] ?? msg;
      }
      throw AuthException('Network Error', msg);
    }
  }

  Future<void> resetPassword(String email, String otp, String newPassword) async {
    try {
      final response = await _dio.post('auth/reset-password', data: {
        'email': email.trim().toLowerCase(),
        'otp': otp,
        'new_password': newPassword,
      });
      if (response.data['success'] != true) {
        throw AuthException('Failed', response.data['message'] ?? 'فشل إعادة تعيين كلمة المرور');
      }
    } on DioException catch (e) {
      String msg = 'فشل إعادة تعيين كلمة المرور';
      if (e.response?.data is Map) {
        msg = e.response?.data['message'] ?? msg;
      }
      throw AuthException('Network Error', msg);
    }
  }
}
