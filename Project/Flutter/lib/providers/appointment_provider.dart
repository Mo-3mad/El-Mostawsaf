import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/api_service.dart';
import '../core/services/database_service.dart';
import '../models/appointment.dart';
import '../models/doctor.dart';

class AppointmentProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  final DatabaseService _databaseService = DatabaseService();

  List<Appointment> _appointments = [];
  List<Doctor> _doctors = [];
  List<Doctor> _filteredDoctors = [];
  List<Map<String, dynamic>> _specializations = [];
  List<Map<String, dynamic>> _availableSlots = [];
  bool _isLoading = false;
  String? _error;
  String _searchQuery = '';
  String _selectedSpecialty = '';
  String? _selectedSpecializationId;

  // Getters
  List<Appointment> get appointments => _appointments;
  List<Doctor> get doctors => _filteredDoctors;
  List<Doctor> get allDoctors => _doctors;
  List<Map<String, dynamic>> get specializations => _specializations;
  List<Map<String, dynamic>> get availableSlots => _availableSlots;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String get searchQuery => _searchQuery;
  String get selectedSpecialty => _selectedSpecialty;
  String? get selectedSpecializationId => _selectedSpecializationId;

  // Pagination state
  int _doctorsOffset = 0;
  bool _hasMoreDoctors = true;
  final int _doctorsLimit = 20;

  int _appointmentsOffset = 0;
  bool _hasMoreAppointments = true;
  final int _appointmentsLimit = 20;

  Timer? _searchDebounce;
  bool _isLoadingMoreDoctors = false;
  bool _isLoadingMoreAppointments = false;

  bool get hasMoreDoctors => _hasMoreDoctors;
  bool get hasMoreAppointments => _hasMoreAppointments;
  bool get isLoadingMoreDoctors => _isLoadingMoreDoctors;
  bool get isLoadingMoreAppointments => _isLoadingMoreAppointments;

  AppointmentProvider() {
    _loadAppointments();
    _loadDoctors();
    _loadSpecializations();
  }

  DateTime? _lastFetchTime;

  // Load appointments from database
  Future<void> _loadAppointments({bool force = false, bool isLoadMore = false}) async {
    // Rate limit to prevent aggressive polling unless forced
    if (!force && !isLoadMore && _lastFetchTime != null && DateTime.now().difference(_lastFetchTime!).inSeconds < 9) {
      return;
    }
    if (!isLoadMore) {
      _lastFetchTime = DateTime.now();
      _appointmentsOffset = 0;
      _hasMoreAppointments = true;
    }

    try {
      if (!isLoadMore) _setLoading(true);

      // 1. Load from local cache immediately so UI doesn't block
      if (!isLoadMore) {
        _databaseService.getUserAppointments().first.then((appointments) {
          if (_appointments.isEmpty) {
            _appointments = appointments.map((data) => Appointment.fromMap(data)).toList();
            // Sort closest to now at the top
            _appointments.sort((a, b) {
              final now = DateTime.now();
              final diffA = a.appointmentDate.difference(now).inSeconds.abs();
              final diffB = b.appointmentDate.difference(now).inSeconds.abs();
              return diffA.compareTo(diffB);
            });
            notifyListeners();
          }
        }).catchError((e) {
          debugPrint('Local DB fetch error: $e');
          return null;
        });
      }

      // 2. Try to fetch fresh data from API
      try {
        final apiAppointments = await _apiService.getAppointments(
          limit: _appointmentsLimit,
          offset: _appointmentsOffset,
        );
        final newAppointments = apiAppointments
            .map((data) => Appointment.fromApiMap(data))
            .toList();
            
        if (newAppointments.length < _appointmentsLimit) {
          _hasMoreAppointments = false;
        }

        if (isLoadMore) {
          _appointments.addAll(newAppointments);
        } else {
          _appointments = newAppointments;
        }

        // Sort closest to now at the top
        _appointments.sort((a, b) {
          final now = DateTime.now();
          final diffA = a.appointmentDate.difference(now).inSeconds.abs();
          final diffB = b.appointmentDate.difference(now).inSeconds.abs();
          return diffA.compareTo(diffB);
        });
      } catch (e) {
        debugPrint('[AppointmentProvider] API Fetch failed: $e');
      }

      notifyListeners();
    } catch (e) {
      _setError('Failed to load appointments: $e');
    } finally {
      if (!isLoadMore) _setLoading(false);
    }
  }

  Future<void> loadMoreAppointments() async {
    if (_isLoadingMoreAppointments || !_hasMoreAppointments || _isLoading) return;
    
    _isLoadingMoreAppointments = true;
    notifyListeners();
    
    _appointmentsOffset += _appointmentsLimit;
    await _loadAppointments(isLoadMore: true);
    
    _isLoadingMoreAppointments = false;
    notifyListeners();
  }

  DateTime? _lastDoctorsFetchTime;

  // Load doctors from API
  Future<void> _loadDoctors({bool force = false, bool isLoadMore = false}) async {
    // Rate limit to prevent aggressive polling unless forced
    if (!force && !isLoadMore && _lastDoctorsFetchTime != null && DateTime.now().difference(_lastDoctorsFetchTime!).inSeconds < 9) {
      return;
    }
    if (!isLoadMore) {
      _lastDoctorsFetchTime = DateTime.now();
      _doctorsOffset = 0;
      _hasMoreDoctors = true;
    }

    try {
      if (!isLoadMore) _setLoading(true);
      _clearError();

      final doctors = await _apiService.getDoctors(
        specializationId: _selectedSpecializationId,
        search: _searchQuery.isNotEmpty ? _searchQuery : null,
        limit: _doctorsLimit,
        offset: _doctorsOffset,
      );

      if (doctors.length < _doctorsLimit) {
        _hasMoreDoctors = false;
      }

      if (isLoadMore) {
        _doctors.addAll(doctors);
      } else {
        _doctors = doctors;
      }
      _applyFilters();
    } catch (e) {
      _setError('Failed to load doctors: $e');
    } finally {
      if (!isLoadMore) _setLoading(false);
    }
  }

  Future<void> loadMoreDoctors() async {
    if (_isLoadingMoreDoctors || !_hasMoreDoctors || _isLoading) return;
    
    _isLoadingMoreDoctors = true;
    notifyListeners();
    
    _doctorsOffset += _doctorsLimit;
    await _loadDoctors(isLoadMore: true);
    
    _isLoadingMoreDoctors = false;
    notifyListeners();
  }

  // Load specializations
  Future<void> _loadSpecializations() async {
    try {
      _specializations = await _apiService.getSpecializations();
      notifyListeners();
    } catch (e) {
      // Silently fail - specializations are optional
      _specializations = [];
    }
  }

  // Load available slots for a doctor
  Future<void> loadAvailableSlots({
    required String doctorId,
    required DateTime date,
  }) async {
    try {
      _setLoading(true);
      _clearError();

      _availableSlots = await _apiService.getAvailableSlots(
        doctorId: doctorId,
        date: date,
      );
      notifyListeners();
    } catch (e) {
      _setError('Failed to load available slots: $e');
      _availableSlots = [];
    } finally {
      _setLoading(false);
    }
  }

  // Book appointment via API
  Future<bool> bookAppointment({
    required String doctorId,
    required DateTime appointmentDate,
    required String timeSlot,
    String? notes,
    String? symptoms,
    String appointmentType = 'disclosure',
  }) async {
    try {
      _setLoading(true);
      _clearError();

      // Get current user ID from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('current_user_id');

      if (userId == null) {
        _setError('User not logged in');
        return false;
      }

      // Parse time slot to combine with date
      final appointmentTime = _combineDateAndTime(appointmentDate, timeSlot);

      // Call API to book appointment
      await _apiService.bookAppointment(
        patientId: userId,
        doctorId: doctorId,
        appointmentTime: appointmentTime,
        durationMinutes: 30,
        notes: notes,
        appointmentType: appointmentType,
      );

      // Save to local database as backup
      final doctor = _doctors.firstWhere((d) => d.id == doctorId);
      final appointmentData = {
        'doctorId': doctorId,
        'doctorName': doctor.name,
        'doctorSpecialty': doctor.specialty,
        'doctorImageUrl': doctor.imageUrl,
        'appointmentDate': appointmentTime,
        'timeSlot': timeSlot,
        'notes': notes,
        'symptoms': symptoms,
        'consultationFee': doctor.consultationFee,
      };

      await _databaseService.bookAppointment(appointmentData);

      // Reload appointments
      await _loadAppointments(force: true);

      return true;
    } catch (e) {
      _setError('Failed to book appointment: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Helper method to combine date and time
  DateTime _combineDateAndTime(DateTime date, String timeSlot) {
    // Parse time slot like "09:00 AM" or "14:30 PM"
    final timePattern =
        RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM)', caseSensitive: false);
    final match = timePattern.firstMatch(timeSlot);

    if (match != null) {
      var hour = int.parse(match.group(1)!);
      final minute = int.parse(match.group(2)!);
      final period = match.group(3)!.toUpperCase();

      // Convert to 24-hour format
      if (period == 'PM' && hour != 12) {
        hour += 12;
      } else if (period == 'AM' && hour == 12) {
        hour = 0;
      }

      return DateTime(date.year, date.month, date.day, hour, minute);
    }

    // Default to 9 AM if parsing fails
    return DateTime(date.year, date.month, date.day, 9, 0);
  }

  // Search doctors (calls API with search parameter)
  void searchDoctors(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    
    if (_searchDebounce?.isActive ?? false) _searchDebounce!.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      _doctorsOffset = 0;
      _hasMoreDoctors = true;
      _doctors = [];
      _filteredDoctors = [];
      notifyListeners();
      _loadDoctors(force: true); // Reload from API with new search query, bypass rate limit
    });
  }

  // Filter by specialty using specialization ID
  Future<void> filterBySpecializationId(String? specializationId) async {
    if (_selectedSpecializationId == specializationId) return;
    _selectedSpecializationId = specializationId;
    _doctorsOffset = 0;
    _hasMoreDoctors = true;
    _doctors = [];
    _filteredDoctors = [];
    notifyListeners();
    await _loadDoctors(force: true);
  }

  // Filter by specialty name (for backward compatibility)
  void filterBySpecialty(String specialty) {
    _selectedSpecialty = specialty;
    _applyFilters();
  }

  // Apply filters to doctors list
  void _applyFilters() {
    _filteredDoctors = _doctors.where((doctor) {
      // Apply search query filter
      if (_searchQuery.isNotEmpty) {
        if (!doctor.matchesSearch(_searchQuery)) {
          return false;
        }
      }

      // Apply specialty filter
      if (_selectedSpecialty.isNotEmpty) {
        if (doctor.specialty.toLowerCase() !=
            _selectedSpecialty.toLowerCase()) {
          return false;
        }
      }

      return true;
    }).toList();

    notifyListeners();
  }

  // Get available specialties
  List<String> get availableSpecialties {
    final specialties =
        _doctors.map((doctor) => doctor.specialty).toSet().toList();
    specialties.sort();
    return specialties;
  }

  // Get upcoming appointments
  List<Appointment> get upcomingAppointments {
    return _appointments
        .where((appointment) => appointment.isUpcoming)
        .toList();
  }

  // Get today's appointments
  List<Appointment> get todaysAppointments {
    return _appointments.where((appointment) => appointment.isToday).toList();
  }

  // Get appointments by status
  List<Appointment> getAppointmentsByStatus(String status) {
    return _appointments
        .where((appointment) =>
            appointment.status.toLowerCase() == status.toLowerCase())
        .toList();
  }

  // Get doctor by ID
  Doctor? getDoctorById(String doctorId) {
    try {
      return _doctors.firstWhere((doctor) => doctor.id == doctorId);
    } catch (e) {
      return null;
    }
  }

  // Get appointment statistics
  Map<String, int> getAppointmentStatistics() {
    final total = _appointments.length;
    final pending = getAppointmentsByStatus('pending').length;
    final confirmed = getAppointmentsByStatus('confirmed').length;
    final completed = getAppointmentsByStatus('completed').length;
    final cancelled = getAppointmentsByStatus('cancelled').length;

    return {
      'total': total,
      'pending': pending,
      'confirmed': confirmed,
      'completed': completed,
      'cancelled': cancelled,
    };
  }

  // Get recent appointments (last 30 days)
  List<Appointment> getRecentAppointments() {
    final thirtyDaysAgo = DateTime.now().subtract(const Duration(days: 30));
    return _appointments
        .where((appointment) => appointment.createdAt.isAfter(thirtyDaysAgo))
        .toList();
  }

  // Get favorite doctors (most booked)
  List<Doctor> getFavoriteDoctors() {
    final doctorBookings = <String, int>{};

    for (final appointment in _appointments) {
      if (appointment.status.toLowerCase() == 'completed') {
        doctorBookings[appointment.doctorId] =
            (doctorBookings[appointment.doctorId] ?? 0) + 1;
      }
    }

    final sortedDoctors = doctorBookings.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sortedDoctors.take(5).map((entry) {
      return _doctors.firstWhere((doctor) => doctor.id == entry.key);
    }).toList();
  }

  // Get available time slots for a doctor on a specific date
  List<String> getAvailableTimeSlots(String doctorId, DateTime date) {
    // Mock time slots - in a real app, this would come from the backend
    final timeSlots = [
      '09:00 AM',
      '10:00 AM',
      '11:00 AM',
      '02:00 PM',
      '03:00 PM',
      '04:00 PM'
    ];

    // Filter out already booked slots
    final bookedSlots = _appointments
        .where((appointment) =>
            appointment.doctorId == doctorId &&
            appointment.appointmentDate.year == date.year &&
            appointment.appointmentDate.month == date.month &&
            appointment.appointmentDate.day == date.day)
        .map((appointment) => appointment.timeSlot)
        .toList();

    return timeSlots.where((slot) => !bookedSlots.contains(slot)).toList();
  }

  // Clear search and filters
  void clearFilters() {
    _searchQuery = '';
    _selectedSpecialty = '';
    _applyFilters();
  }

  // Cancel/delete an appointment
  Future<bool> cancelAppointment(String appointmentId) async {
    try {
      _setLoading(true);
      _clearError();

      final success = await _apiService.cancelAppointment(appointmentId);
      if (success) {
        await _loadAppointments(force: true);
        return true;
      }
      return false;
    } catch (e) {
      _setError('Failed to cancel appointment: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Update/Edit an appointment
  Future<bool> updateAppointment(
    String appointmentId, {
    required DateTime appointmentTime,
    String? notes,
  }) async {
    try {
      _setLoading(true);
      _clearError();

      final success = await _apiService.updateAppointment(
        appointmentId,
        appointmentTime: appointmentTime,
        notes: notes,
      );
      if (success) {
        await _loadAppointments(force: true);
        return true;
      }
      return false;
    } catch (e) {
      _setError('Failed to update appointment: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Refresh data
  Future<void> refreshData({bool force = false}) async {
    await _loadAppointments(force: force);
    await _loadDoctors(force: force);
  }

  // Refresh only appointments
  Future<void> refreshAppointments({bool force = false}) async {
    await _loadAppointments(force: force);
  }

  // Set loading state
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  // Set error message
  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  // Clear error message
  void _clearError() {
    _error = null;
    notifyListeners();
  }

  // Clear error manually
  void clearError() {
    _clearError();
  }
}
