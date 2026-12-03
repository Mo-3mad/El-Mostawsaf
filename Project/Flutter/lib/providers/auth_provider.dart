import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/services/auth_service.dart';
import '../core/services/api_service.dart';
import 'ai_provider.dart';
import 'profile_provider.dart';
import 'health_provider.dart';

class AuthProvider with ChangeNotifier {
  final AuthService _authService = AuthService();
  final LocalAuthentication _localAuth = LocalAuthentication();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  
  bool _isLoading = false;
  String? _error;
  Map<String, dynamic>? _userProfile;
  bool _requires2FA = false;
  String? _pendingEmail;

  bool get isLoading => _isLoading;
  String? get error => _error;
  Map<String, dynamic>? get userProfile => _userProfile;
  bool get isAuthenticated => _userProfile != null;
  bool get requires2FA => _requires2FA;
  String? get pendingEmail => _pendingEmail;
  bool get is2FAUserEnabled => _userProfile?['is_2fa_enabled'] == true;

  AuthProvider() {
    _init();
  }

  Future<void> _init() async {
    _setLoading(true);
    final authed = await _authService.isAuthenticated();
    if (authed) {
      // 1. Ensure token is copied to ApiService secure storage if it's in SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final sharedToken = prefs.getString('auth_token');
      if (sharedToken != null && sharedToken.isNotEmpty) {
        final secureToken = await ApiService.getAuthToken();
        if (secureToken == null || secureToken.isEmpty) {
          debugPrint('[AuthProvider] Restoring token from SharedPreferences to secure storage.');
          await ApiService.saveAuthToken(sharedToken);
        }
      }

      _userProfile = await _authService.getUserProfile();
      
      // If critical profile fields are missing, or user name is generic, refresh profile
      final name = userDisplayName;
      final email = userEmail;
      final id = userId;
      final phone = _userProfile?['phone'];
      if (name == 'User' || email.isEmpty || id.isEmpty || phone == null || phone.toString().isEmpty) {
        debugPrint('[AuthProvider] Profile incomplete (name: $name, email: $email, id: $id, phone: $phone). Refreshing...');
        await _authService.refreshProfile();
        _userProfile = await _authService.getUserProfile();
      }
    }
    _setLoading(false);
  }

  /// Sign in using the Vercel Backend
  Future<bool> signInWithEmailAndPassword({
    required String email,
    required String password,
    bool rememberMe = false,
  }) async {
    try {
      _setLoading(true);
      _clearError();

      final result = await _authService.signInViaApi(
        email: email,
        password: password,
        rememberMe: rememberMe,
      );

      if (result['requires_2fa'] == true) {
        _requires2FA = true;
        _pendingEmail = email;
        notifyListeners();
        return true; // Return true to indicate successful credentials, but we still need 2FA
      }

      _requires2FA = false;
      _userProfile = result['user'];

      // Save credentials securely for biometric login
      try {
        await _secureStorage.write(key: 'biometric_email', value: email);
        await _secureStorage.write(key: 'biometric_password', value: password);
        debugPrint('[AuthProvider] Saved credentials securely for biometrics');
      } catch (e) {
        debugPrint('[AuthProvider] Failed to save biometric credentials: $e');
      }

      notifyListeners();
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> registerInit({
    required String email,
    required String phone,
  }) async {
    try {
      _setLoading(true);
      _clearError();

      await _authService.initRegistrationViaApi(email: email, phone: phone);
      _pendingEmail = email;

      notifyListeners();
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Register using the Vercel Backend
  Future<bool> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    String? profilePhoto,
    bool rememberMe = false,
    required String otp,
  }) async {
    try {
      _setLoading(true);
      _clearError();

      final result = await _authService.registerViaApi(
        email: email,
        password: password,
        fullName: fullName,
        phone: phone,
        profilePhoto: profilePhoto,
        rememberMe: rememberMe,
        otp: otp,
      );

      _userProfile = result['user'];

      // Save credentials securely for biometric login
      try {
        await _secureStorage.write(key: 'biometric_email', value: email);
        await _secureStorage.write(key: 'biometric_password', value: password);
        debugPrint('[AuthProvider] Saved credentials securely for biometrics');
      } catch (e) {
        debugPrint('[AuthProvider] Failed to save biometric credentials: $e');
      }

      notifyListeners();
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Verify 2FA Login
  Future<bool> verifyLogin2FA({
    required String email,
    required String otp,
    bool rememberMe = false,
  }) async {
    try {
      _setLoading(true);
      _clearError();

      final result = await _authService.verifyLogin2FaViaApi(
        email: email,
        otp: otp,
        rememberMe: rememberMe,
      );

      _requires2FA = false;
      _userProfile = result['user'];

      notifyListeners();
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> send2FASetupOtp() async {
    try {
      _setLoading(true);
      _clearError();
      await _authService.send2FASetupOtpViaApi();
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> verify2FASetupOtp(String otp) async {
    try {
      _setLoading(true);
      _clearError();
      await _authService.verify2FASetupOtpViaApi(otp);
      if (_userProfile != null) {
        _userProfile!['is_2fa_enabled'] = true;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('user_is_2fa_enabled', true);
      }
      notifyListeners();
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> toggle2FA(bool enable) async {
    try {
      _setLoading(true);
      _clearError();

      await _authService.toggle2FaViaApi(enable);
      if (_userProfile != null) {
        _userProfile!['is_2fa_enabled'] = enable;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('user_is_2fa_enabled', enable);
      }
      notifyListeners();
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> signOut({BuildContext? context}) async {
    if (context != null) {
      try {
        Provider.of<AiProvider>(context, listen: false).clearAndReset();
      } catch (_) {}
      try {
        Provider.of<ProfileProvider>(context, listen: false).clear();
      } catch (_) {}
      try {
        Provider.of<HealthProvider>(context, listen: false).clear();
      } catch (_) {}
    }
    await _authService.logout();
    _userProfile = null;
    notifyListeners();
  }

  Future<bool> completePatientProfile(Map<String, dynamic> data) async {
    try {
      _setLoading(true);
      _clearError();
      await ApiService().post('patients/history', data: data);
      
      if (data.containsKey('date_of_birth')) {
        await updateUserProfile({'date_of_birth': data['date_of_birth']});
      }

      await _authService.refreshProfile(); // Refresh profile so date_of_birth is loaded
      _userProfile = await _authService.getUserProfile();
      notifyListeners();
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> forgotPassword(String email) async {
    try {
      _setLoading(true);
      _clearError();
      await _authService.forgotPassword(email);
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> verifyOtp(String email, String otp) async {
    try {
      _setLoading(true);
      _clearError();
      await _authService.verifyOtp(email, otp);
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> resetPassword(String email, String otp, String newPassword) async {
    try {
      _setLoading(true);
      _clearError();
      await _authService.resetPassword(email, otp, newPassword);
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  String get userId => _userProfile?['id']?.toString() ?? '';
  String get userEmail => _userProfile?['email'] ?? '';
  String get userDisplayName => 
    _userProfile?['fullName'] ?? 
    _userProfile?['full_name'] ?? 
    _userProfile?['name'] ?? 
    _userProfile?['displayName'] ?? 
    'User';
  String? get userPhotoUrl => _userProfile?['profile_photo'] ?? _userProfile?['photoUrl'] ?? _userProfile?['image'];

  String? get userBirthDate => _userProfile?['date_of_birth']?.toString();

  int? get userAge {
    final dobStr = userBirthDate;
    if (dobStr == null || dobStr.isEmpty) {
      final ageVal = _userProfile?['age'];
      if (ageVal != null) {
        if (ageVal is int) return ageVal;
        return int.tryParse(ageVal.toString());
      }
      return null;
    }
    try {
      final dob = DateTime.parse(dobStr);
      final today = DateTime.now();
      int age = today.year - dob.year;
      if (today.month < dob.month || (today.month == dob.month && today.day < dob.day)) {
        age--;
      }
      return age;
    } catch (_) {
      final ageVal = _userProfile?['age'];
      if (ageVal != null) {
        if (ageVal is int) return ageVal;
        return int.tryParse(ageVal.toString());
      }
      return null;
    }
  }

  Future<bool> updateUserProfile(Map<String, dynamic> data) async {
    try {
      _setLoading(true);
      _clearError();
      
      // Update profile on backend
      final updatedData = await _authService.updateProfileViaApi(data);
      
      // Update local state
      if (_userProfile != null) {
        // Map the backend structure back to the userProfile fields
        final mappedData = <String, dynamic>{};
        if (updatedData.containsKey('full_name')) {
          mappedData['fullName'] = updatedData['full_name'];
          mappedData['full_name'] = updatedData['full_name'];
        }
        if (updatedData.containsKey('phone')) {
          mappedData['phone'] = updatedData['phone'];
        }
        if (updatedData.containsKey('date_of_birth')) {
          mappedData['date_of_birth'] = updatedData['date_of_birth'];
        }
        if (updatedData.containsKey('profile_photo')) {
          mappedData['profile_photo'] = updatedData['profile_photo'];
        }
        
        _userProfile = {..._userProfile!, ...mappedData};
        notifyListeners();
      }
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> enableBiometricAuth() async {
    try {
      final isSupported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (!isSupported || !canCheck) {
        debugPrint('[AuthProvider] Biometrics not supported on device');
        return false;
      }

      final authenticated = await _localAuth.authenticate(
        localizedReason: 'Please authenticate to enable biometric login',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );

      if (authenticated) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('biometric_enabled', true);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('[AuthProvider] Error enabling biometric: $e');
      return false;
    }
  }

  Future<void> disableBiometricAuth() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('biometric_enabled', false);
    await _secureStorage.delete(key: 'biometric_email');
    await _secureStorage.delete(key: 'biometric_password');
    notifyListeners();
  }

  Future<bool> isBiometricEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('biometric_enabled') ?? false;
    if (!enabled) return false;

    try {
      final isSupported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return isSupported && canCheck;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateWithBiometrics() async {
    try {
      final isSupported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (!isSupported || !canCheck) {
        _setError('Biometrics not supported on this device');
        return false;
      }

      // Step 1: Show the OS biometric/PIN prompt
      final authenticated = await _localAuth.authenticate(
        localizedReason: 'Sign in to El-Mostawsaf using biometrics',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );

      if (!authenticated) return false;

      // Step 2: Fingerprint passed — restore the existing local session
      // NO network call needed. Just reload the user profile from SharedPreferences.
      _userProfile = await _authService.getUserProfile();

      if (_userProfile == null || userId.isEmpty) {
        // Profile missing from local storage — need a fresh login
        debugPrint('[AuthProvider] Biometric: no local session found, need fresh login.');
        _setError('Session expired. Please log in with email/password once to restore your session.');
        return false;
      }

      debugPrint('[AuthProvider] ✅ Biometric unlock successful (offline session restored)');
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('[AuthProvider] Biometric auth error: $e');
      _setError(e.toString());
      return false;
    }
  }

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
    notifyListeners();
  }

  void clearError() => _clearError();
}
