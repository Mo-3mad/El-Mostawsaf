import 'dart:async';
import 'package:flutter/material.dart';
import '../core/services/api_service.dart';

class CallProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();

  List<Map<String, dynamic>> _doctors = [];
  bool _isLoading = false;
  String? _errorMessage;

  // Active call details
  String? _channelName;
  String? _token;
  int _queuePosition = 0;
  String? _currentDoctorId;
  String? _currentPatientId;
  String? _currentDoctorName;
  
  Timer? _queueTimer;

  List<Map<String, dynamic>> get doctors => _doctors;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get channelName => _channelName;
  String? get token => _token;
  int get queuePosition => _queuePosition;
  String? get currentDoctorId => _currentDoctorId;
  String? get currentPatientId => _currentPatientId;
  String? get currentDoctorName => _currentDoctorName;

  Future<void> fetchLiveDoctors(String specializationId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _doctors = await _apiService.getLiveDoctors(specializationId);
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _doctors = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> startConsultation({
    required String doctorId,
    required String doctorName,
    required String patientId,
    required BuildContext context,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _currentDoctorId = doctorId;
    _currentPatientId = patientId;
    _currentDoctorName = doctorName;
    notifyListeners();

    try {
      final response = await _apiService.joinCall(doctorId, patientId);
      final status = response['status'] as String?;

      if (status == 'connected') {
        _token = response['token'] as String?;
        _channelName = response['channelName'] as String?;
        _isLoading = false;
        notifyListeners();

        // Push to VideoCallScreen
        if (context.mounted) {
          Navigator.pushNamed(context, '/video-call');
        }
      } else if (status == 'queued') {
        _queuePosition = response['position'] as int? ?? 1;
        _isLoading = false;
        notifyListeners();

        // Push to QueueWaitingScreen
        if (context.mounted) {
          Navigator.pushNamed(context, '/queue-waiting');
        }
      } else {
        throw Exception('غير قادر على بدء الاستشارة');
      }
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
    }
  }

  void startQueuePolling(BuildContext context) {
    _queueTimer?.cancel();
    if (_currentDoctorId == null || _currentPatientId == null) return;

    _queueTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      try {
        final response = await _apiService.getQueueStatus(_currentDoctorId!, _currentPatientId!);
        final status = response['status'] as String?;

        if (status == 'connected') {
          _queueTimer?.cancel();
          _token = response['token'] as String?;
          _channelName = response['channelName'] as String?;
          notifyListeners();

          // Push to VideoCallScreen
          if (context.mounted) {
            Navigator.pushReplacementNamed(context, '/video-call');
          }
        } else if (status == 'queued') {
          _queuePosition = response['position'] as int? ?? 1;
          notifyListeners();
        }
      } catch (e) {
        debugPrint('[Queue Polling] Error: $e');
      }
    });
  }

  void stopQueuePolling() {
    _queueTimer?.cancel();
    _queueTimer = null;
  }

  Future<void> endCall() async {
    stopQueuePolling();
    if (_currentDoctorId != null) {
      try {
        await _apiService.hangupCall(_currentDoctorId!);
      } catch (e) {
        debugPrint('[End Call] Hangup API error: $e');
      }
    }

    _token = null;
    _channelName = null;
    _queuePosition = 0;
    _currentDoctorId = null;
    _currentPatientId = null;
    _currentDoctorName = null;
    notifyListeners();
  }

  @override
  void dispose() {
    stopQueuePolling();
    super.dispose();
  }
}
