import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../../models/doctor.dart';
import '../network/interceptors/refresh_token_interceptor.dart';
import '../network/interceptors/retry_interceptor.dart';
import '../network/interceptors/security_headers_interceptor.dart';

class ApiService {
  final Dio _dio = Dio();
  static const _secureStorage = FlutterSecureStorage();
  static const _authTokenKey = 'access_token';
  static const _refreshTokenKey = 'refresh_token';

  ApiService() {
    // Get base URL from environment variables with fallback
    var baseUrl = dotenv.env['API_BASE_URL'] ??
        'https://el-mostawsaf-backend.vercel.app/api/';

    if (!baseUrl.endsWith('/')) {
      baseUrl += '/';
    }

    _dio.options.baseUrl = baseUrl;
    _dio.options.connectTimeout = const Duration(minutes: 7);
    _dio.options.receiveTimeout = const Duration(minutes: 7);

    // Add interceptors in order:
    // 1. Security headers interceptor (adds security headers to all requests)
    _dio.interceptors.add(SecurityHeadersInterceptor());

    // 2. Retry interceptor (handles network failures with exponential backoff)
    _dio.interceptors.add(RetryInterceptor(dio: _dio, maxRetries: 3));

    // 3. Refresh token interceptor (handles 401 errors)
    _dio.interceptors.add(RefreshTokenInterceptor(_dio));

    // 4. Auth token interceptor (adds Bearer token to requests)
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        // Add authorization token if available
        final token = await _secureStorage.read(key: _authTokenKey);
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        if (options.data is! FormData) {
          options.headers['Content-Type'] = 'application/json';
        }
        return handler.next(options);
      },
      onResponse: (response, handler) {
        return handler.next(response);
      },
      onError: (error, handler) {
        return handler.next(error);
      },
    ));
  }

  Future<Response> post(String path,
      {dynamic data,
      Map<String, dynamic>? queryParameters,
      Options? options}) async {
    try {
      return await _dio.post(path,
          data: data, queryParameters: queryParameters, options: options);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Generic error handler
  Exception _handleError(DioException e) {
    if (e.response?.data != null) {
      final data = e.response!.data;
      if (data is Map) {
        if (data['message'] != null) {
          return Exception(data['message']);
        }
        if (data['detail'] != null) {
          return Exception('Validation Error: ${data['detail']}');
        }
        return Exception('Server Response: $data');
      }
      return Exception('Server Response: ${e.response?.data}');
    }

    switch (e.response?.statusCode) {
      case 401:
        return Exception('Unauthorized - Please login again');
      case 404:
        return Exception('Not found');
      case 409:
        return Exception('This time slot is already booked');
      default:
        return Exception('Network error: ${e.message}');
    }
  }

  Future<Map<String, dynamic>> sendChatMessage(
      {required String message, required String? sessionId}) async {
    try {
      final response = await _dio.post(
        'chat',
        data: {
          'message': message,
          'session_id': sessionId,
        },
        options: Options(
          headers: {
            if (sessionId != null) 'X-Session-ID': sessionId,
          },
        ),
      );

      if (response.data is Map<String, dynamic>) {
        final data = response.data as Map<String, dynamic>;

        // If the backend already wrapped it inside 'data', return it directly
        if (data.containsKey('data')) {
          return data;
        }

        // If the backend returned the direct AI response map, wrap it safely for the UI
        return {'success': true, 'data': data};
      }

      throw Exception('Invalid AI response structure');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> uploadMedicalImage({
    required String filePath,
    required String patientId,
    String? message,
  }) async {
    try {
      // 1. Prepare FormData with real file stream
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          filePath,
          filename: filePath.split('/').last,
        ),
        if (message != null && message.isNotEmpty) 'message': message,
        if (message != null && message.isNotEmpty) 'prompt': message,
      });

      // 2. Make the POST request with multipart headers to vision/analyze
      final response = await _dio.post(
        'vision/analyze',
        data: formData,
        options: Options(
          headers: {
            'X-Session-ID': patientId,
          },
        ),
      );

      // 3. Smart Parsing for the response data to match UI expectations
      if (response.data is Map<String, dynamic>) {
        final responseData = response.data as Map<String, dynamic>;

        // Extract the actual medical text from 'refined' or 'result'
        final String? medicalText = responseData['refined']?.toString() ??
            responseData['result']?.toString();

        if (medicalText != null && medicalText.isNotEmpty) {
          return {
            'success': true,
            'data': medicalText, // Forwarding the clean text to the provider/UI
          };
        }
        return responseData;
      }

      throw Exception('Invalid response structure');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> uploadPdfDocument({
    required String filePath,
    String? sessionId,
  }) async {
    try {
      // 1. Prepare FormData with real file stream
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          filePath,
          filename: filePath.split('/').last,
        ),
      });

      // 2. Make the POST request with multipart headers to 'upload'
      final response = await _dio.post(
        'upload',
        data: formData,
        options: Options(
          headers: {
            if (sessionId != null) 'X-Session-ID': sessionId,
          },
        ),
      );

      // Handle Map response safely and return generated session_id
      if (response.data is Map) {
        final resMap = response.data as Map<String, dynamic>;
        return {
          'success': true,
          'session_id': resMap['session_id'],
          'data': resMap['result'] ??
              resMap['refined'] ??
              resMap['message'] ??
              'تم الرفع بنجاح',
        };
      } else if (response.data is String) {
        return {
          'success': true,
          'data': response.data.toString(),
        };
      }

      return {'success': true, 'data': 'تم معالجة الملف بنجاح'};
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Get health tips - Mock implementation
  Future<List<String>> getHealthTips() async {
    // TODO: Replace with actual API implementation
    await Future.delayed(const Duration(milliseconds: 500));
    return _getDefaultHealthTips();
  }

  // Analyze health data - Mock implementation
  Future<String> analyzeHealthData(Map<String, dynamic> healthData) async {
    // TODO: Replace with actual API implementation
    await Future.delayed(const Duration(milliseconds: 800));
    return 'Health data analysis is temporarily unavailable. Please consult with a healthcare professional.';
  }

  // Get system prompt for AI chat
  // ignore: unused_element
  String _getSystemPrompt(String? context) {
    const basePrompt =
        '''You are El-Mostawsaf, a helpful AI health assistant for a telemedicine app. 
    You provide general health information, wellness tips, and guidance. 
    Always remind users to consult healthcare professionals for medical advice.
    Keep responses concise, friendly, and professional.
    Do not provide medical diagnoses or treatment recommendations.''';

    if (context != null) {
      return '$basePrompt\n\nContext: $context';
    }
    return basePrompt;
  }

  // Format health data for AI analysis
  // ignore: unused_element
  String _formatHealthData(Map<String, dynamic> healthData) {
    final buffer = StringBuffer();

    if (healthData['heartRate'] != null) {
      buffer.writeln('Heart Rate: ${healthData['heartRate']} BPM');
    }
    if (healthData['bloodPressure'] != null) {
      buffer.writeln('Blood Pressure: ${healthData['bloodPressure']}');
    }
    if (healthData['oxygenSaturation'] != null) {
      buffer.writeln('Oxygen Saturation: ${healthData['oxygenSaturation']}%');
    }
    if (healthData['steps'] != null) {
      buffer.writeln('Steps: ${healthData['steps']}');
    }
    if (healthData['sleepHours'] != null) {
      buffer.writeln('Sleep: ${healthData['sleepHours']} hours');
    }

    return buffer.toString();
  }

  // Default health tips when API is unavailable
  List<String> _getDefaultHealthTips() {
    return [
      'Stay hydrated by drinking 8 glasses of water daily',
      'Take regular breaks from screens to rest your eyes',
      'Get at least 7-8 hours of quality sleep each night',
    ];
  }


  // ==================== DOCTORS API ====================

  // Get all doctors with optional filters
  Future<List<Doctor>> getDoctors({
    String? specializationId,
    String? search,
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      final queryParams = <String, dynamic>{
        'limit': limit,
        'offset': offset,
      };
      if (specializationId != null) {
        queryParams['specialization_id'] = specializationId;
      }
      if (search != null) {
        queryParams['search'] = search;
      }

      final response = await _dio.get(
        'doctors',
        queryParameters: queryParams.isEmpty ? null : queryParams,
      );

      final data = response.data as Map<String, dynamic>;
      if (data['success'] == true && data['data'] is List) {
        return (data['data'] as List)
            .map((doctorData) => Doctor.fromApiMap(doctorData))
            .toList();
      }
      throw Exception('Invalid response from server');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Get doctor specializations
  Future<List<Map<String, dynamic>>> getSpecializations() async {
    try {
      final response = await _dio.get('doctors/specializations');
      final data = response.data as Map<String, dynamic>;
      if (data['success'] == true && data['data'] is List) {
        return (data['data'] as List).cast<Map<String, dynamic>>();
      }
      throw Exception('Invalid response from server');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Get doctor details by ID
  Future<Doctor> getDoctorById(String doctorId) async {
    try {
      final response = await _dio.get('doctors/$doctorId');
      final data = response.data as Map<String, dynamic>;
      if (data['success'] == true && data['data'] != null) {
        return Doctor.fromApiMap(data['data']);
      }
      throw Exception('Doctor not found');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Get available slots for a doctor
  Future<List<Map<String, dynamic>>> getAvailableSlots({
    required String doctorId,
    required DateTime date,
  }) async {
    try {
      final dateString =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final response = await _dio.get(
        'doctors/$doctorId/slots',
        queryParameters: {'date': dateString},
      );

      final data = response.data as Map<String, dynamic>;
      if (data['success'] == true && data['data'] != null) {
        final slotsData = data['data'] as Map<String, dynamic>;
        if (slotsData['slots'] is List) {
          return (slotsData['slots'] as List).cast<Map<String, dynamic>>();
        }
      }
      throw Exception('Invalid response from server');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // ==================== APPOINTMENTS API ====================

  // Book an appointment
  Future<Map<String, dynamic>> bookAppointment({
    required String patientId,
    required String doctorId,
    required DateTime appointmentTime,
    int durationMinutes = 30,
    String? notes,
    String appointmentType = 'disclosure',
  }) async {
    try {
      final response = await _dio.post(
        'appointments',
        data: {
          'patient_id': patientId,
          'doctor_id': doctorId,
          'appointment_time': appointmentTime.toUtc().toIso8601String(),
          'duration_minutes': durationMinutes,
          'notes': notes,
          'appointment_type': appointmentType,
        },
      );

      final data = response.data as Map<String, dynamic>;
      if (data['success'] == true && data['data'] != null) {
        return data['data'];
      }
      throw Exception('Failed to book appointment');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Get user appointments
  Future<List<Map<String, dynamic>>> getAppointments({
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      final response = await _dio.get(
        'appointments',
        queryParameters: {'limit': limit, 'offset': offset},
      );

      final data = response.data;

      // 1. If the response is directly a List
      if (data is List) {
        return data
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
      }

      // 2. If the response is a Map
      if (data is Map) {
        final nestedData =
            data['data'] ?? data['appointments'] ?? data['results'] ?? data;

        if (nestedData is List) {
          return nestedData
              .map((item) => Map<String, dynamic>.from(item as Map))
              .toList();
        }

        if (data['success'] == true && data['data'] == null) {
          return [];
        }
      }

      return [];
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      print('[ApiService] Error parsing appointments: $e');
      return [];
    }
  }

  // Cancel an appointment
  Future<bool> cancelAppointment(String appointmentId) async {
    try {
      final response = await _dio.delete('appointments/$appointmentId');

      if (response.data is Map) {
        final data = response.data as Map;
        return data['success'] == true;
      }
      return false;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Update an appointment
  Future<bool> updateAppointment(
    String appointmentId, {
    required DateTime appointmentTime,
    String? notes,
  }) async {
    try {
      final response = await _dio.patch(
        'appointments/$appointmentId',
        data: {
          'appointment_time': appointmentTime.toUtc().toIso8601String(),
          if (notes != null) 'notes': notes,
        },
      );

      if (response.data is Map) {
        final data = response.data as Map;
        return data['success'] == true;
      }
      return false;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // ==================== NOTIFICATIONS API ====================

  // Get notifications
  Future<Map<String, dynamic>> getNotifications() async {
    try {
      final response = await _dio.get('notifications');
      final data = response.data as Map<String, dynamic>;
      if (data['success'] == true && data['data'] != null) {
        return data['data'];
      }
      throw Exception('Invalid response from server');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Mark notification as read
  Future<void> markNotificationAsRead(String notificationId) async {
    try {
      await _dio.patch('notifications/$notificationId/read');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Mark all notifications as read
  Future<void> markAllNotificationsAsRead() async {
    try {
      await _dio.patch('notifications/read-all');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  /// Save authentication token securely
  static Future<void> saveAuthToken(String token) async {
    await _secureStorage.write(key: _authTokenKey, value: token);
  }

  /// Save refresh token securely
  static Future<void> saveRefreshToken(String token) async {
    await _secureStorage.write(key: _refreshTokenKey, value: token);
  }

  /// Get authentication token
  static Future<String?> getAuthToken() async {
    return await _secureStorage.read(key: _authTokenKey);
  }

  /// Get refresh token
  static Future<String?> getRefreshToken() async {
    return await _secureStorage.read(key: _refreshTokenKey);
  }

  /// Delete authentication tokens (logout)
  static Future<void> deleteAuthToken() async {
    await _secureStorage.delete(key: _authTokenKey);
    await _secureStorage.delete(key: _refreshTokenKey);
  }

  // ==================== VIDEO CALLS API ====================

  // ========================= FILES API =========================

  Future<List<Map<String, dynamic>>?> getPatientFiles() async {
    try {
      final response = await _dio.get('files');
      final data = response.data;
      if (data is Map && data['success'] == true && data['data'] is List) {
        return List<Map<String, dynamic>>.from(data['data']);
      }
      return null;
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      return null;
    }
  }

  Future<bool> uploadPatientFile(
      String title, String fileName, String base64Data) async {
    try {
      final response = await _dio.post('files', data: {
        'title': title,
        'file_name': fileName,
        'file_base64': base64Data,
        'patient_id':
            null // Used only by doctors on the backend, for patient role it uses req.user.id
      });
      if (response.data is Map) {
        return response.data['success'] == true;
      }
      return false;
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      return false;
    }
  }

  Future<bool> deletePatientFile(int fileId) async {
    try {
      final response = await _dio.delete('files/$fileId');
      if (response.data is Map) {
        return response.data['success'] == true;
      }
      return false;
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      return false;
    }
  }

  // ========================= AI ANALYSIS API =========================

  // Get online doctors by specialization ID
  Future<List<Map<String, dynamic>>> getLiveDoctors(
      String specializationId) async {
    try {
      final response = await _dio.get('call/doctors/$specializationId');
      if (response.data is List) {
        return List<Map<String, dynamic>>.from(
          (response.data as List)
              .map((e) => Map<String, dynamic>.from(e as Map)),
        );
      } else if (response.data is Map && response.data['data'] is List) {
        return List<Map<String, dynamic>>.from(
          (response.data['data'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map)),
        );
      }
      return [];
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Join call or queue
  Future<Map<String, dynamic>> joinCall(
      String doctorId, String patientId) async {
    try {
      final response = await _dio.post(
        'call/join',
        data: {
          'doctorId': doctorId,
          'patientId': patientId,
        },
      );
      if (response.data is Map) {
        return Map<String, dynamic>.from(response.data as Map);
      }
      throw Exception('استجابة غير صالحة من الخادم');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Get queue status
  Future<Map<String, dynamic>> getQueueStatus(
      String doctorId, String patientId) async {
    try {
      final response = await _dio.get('call/queue-status/$doctorId/$patientId');
      if (response.data is Map) {
        return Map<String, dynamic>.from(response.data as Map);
      }
      throw Exception('استجابة غير صالحة من الخادم');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Hang up call
  Future<void> hangupCall(String doctorId) async {
    try {
      await _dio.post(
        'call/hangup',
        data: {
          'doctorId': doctorId,
        },
      );
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Get AI Reports from Backend
  Future<List<Map<String, dynamic>>> getAiReports() async {
    try {
      final response = await _dio.get('ai-analysis/reports');

      final data = response.data;
      if (data is Map && data['success'] == true && data['data'] is List) {
        return List<Map<String, dynamic>>.from(
          (data['data'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map)),
        );
      }
      return [];
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      print('[ApiService] Error fetching AI reports: $e');
      return [];
    }
  }

  // Get Patient Summary (including doctor records/diagnoses) from Backend
  Future<Map<String, dynamic>?> getPatientSummary(String patientId) async {
    try {
      final response = await _dio.get('patients/$patientId/summary');

      final data = response.data;
      if (data is Map && data['success'] == true && data['data'] is Map) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }
      return null;
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      print('[ApiService] Error fetching patient summary: $e');
      return null;
    }
  }

  // Delete Medical Record from Backend
  Future<bool> deleteMedicalRecord(int recordId) async {
    try {
      final response = await _dio.delete('records/$recordId');
      if (response.data is Map) {
        final data = response.data as Map;
        return data['success'] == true;
      }
      return false;
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      print('[ApiService] Error deleting medical record: $e');
      return false;
    }
  }

  // Create AI Report in Backend
  Future<Map<String, dynamic>?> createAiReport(
      Map<String, dynamic> reportData) async {
    try {
      final response = await _dio.post(
        'ai-analysis/reports',
        data: reportData,
      );

      final data = response.data;
      if (data is Map && data['success'] == true) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }
      return null;
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      print('[ApiService] Error creating AI report: $e');
      return null;
    }
  }

  // Change Password
  Future<Map<String, dynamic>?> changePassword(
      String currentPassword, String newPassword) async {
    try {
      final response = await _dio.put(
        'settings/password',
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );

      final data = response.data;
      if (data is Map && data['success'] == true) {
        return {
          'success': true,
          'message': data['message'] ?? 'Password updated successfully'
        };
      }
      return null;
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      print('[ApiService] Error changing password: $e');
      return null;
    }
  }

  // Delete AI Report in Backend
  Future<bool> deleteAiReport(int reportId) async {
    try {
      final response = await _dio.delete('ai-analysis/reports/$reportId');
      if (response.data is Map) {
        final data = response.data as Map;
        return data['success'] == true;
      }
      return false;
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      print('[ApiService] Error deleting AI report: $e');
      return false;
    }
  }

  // Get Chat Sessions from Backend
  Future<List<Map<String, dynamic>>?> getChatSessions() async {
    try {
      final response = await _dio.get('chat-sessions');

      final data = response.data;
      if (data is Map && data['success'] == true && data['data'] is List) {
        return List<Map<String, dynamic>>.from(
          (data['data'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map)),
        );
      }
      return [];
    } on DioException catch (e) {
      print('[ApiService] DioError fetching chat sessions: $e');
      return null;
    } catch (e) {
      print('[ApiService] Error fetching chat sessions: $e');
      return null;
    }
  }

  // Create Chat Session in Backend
  Future<Map<String, dynamic>?> createChatSession(
      String title, String modelUsed) async {
    try {
      final response = await _dio.post(
        'chat-sessions',
        data: {
          'title': title,
          'model_used': modelUsed,
        },
      );

      final data = response.data;
      if (data is Map && data['success'] == true) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }
      return null;
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      print('[ApiService] Error creating chat session: $e');
      return null;
    }
  }

  // Get Chat Messages from Backend
  Future<List<Map<String, dynamic>>> getChatMessages(String sessionId) async {
    try {
      final response = await _dio.get('chat-sessions/$sessionId/messages');

      final data = response.data;
      if (data is Map && data['success'] == true && data['data'] is List) {
        return List<Map<String, dynamic>>.from(
          (data['data'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map)),
        );
      }
      return [];
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      print('[ApiService] Error fetching chat messages: $e');
      return [];
    }
  }

  // Save Chat Message in Backend
  Future<Map<String, dynamic>?> saveChatMessage(
    String sessionId,
    String content,
    String role, {
    int tokensUsed = 0,
    String modelVersion = '1.0.0',
  }) async {
    try {
      final response = await _dio.post(
        'chat-sessions/$sessionId/messages',
        data: {
          'content': content,
          'message_role': role,
          'tokens_used': tokensUsed,
          'model_version': modelVersion,
        },
      );

      final data = response.data;
      if (data is Map && data['success'] == true) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }
      return null;
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      print('[ApiService] Error saving chat message: $e');
      return null;
    }
  }

  // Delete Chat Session in Backend
  Future<bool> deleteChatSession(String sessionId) async {
    try {
      final response = await _dio.delete('chat-sessions/$sessionId');
      if (response.data is Map) {
        final data = response.data as Map;
        return data['success'] == true;
      }
      return false;
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      print('[ApiService] Error deleting chat session: $e');
      return false;
    }
  }
  Future<bool> sendWearableDataBatch(Map<String, dynamic> payload) async {
    try {
      final response = await _dio.post('wearable/data/batch', data: payload);
      print('[ApiService] sendWearableDataBatch response status: ${response.statusCode}');
      return response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300;
    } catch (e) {
      print('[ApiService] Error sending wearable data batch: $e');
      return false;
    }
  }

  Future<Map<String, dynamic>?> getWearableDailyAnalysis(String sessionId) async {
    try {
      final response = await _dio.get('wearable/daily-analysis/$sessionId');
      print('[ApiService] getWearableDailyAnalysis response status: ${response.statusCode}');
      final data = response.data;
      if (data is Map<String, dynamic>) {
        if (data.containsKey('data')) {
          return Map<String, dynamic>.from(data['data'] as Map);
        }
        return data;
      } else if (data is List) {
        return {'analyses': data};
      }
      return null;
    } catch (e) {
      print('[ApiService] Error getting wearable daily analysis: $e');
      return null;
    }
  }
}
