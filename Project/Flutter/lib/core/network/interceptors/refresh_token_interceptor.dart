import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/api_service.dart';
import '../../utils/app_navigator.dart';
import '../../../views/auth/login_screen.dart';
import '../../../providers/auth_provider.dart';
import '../../../l10n/app_localizations.dart';

/// Refresh Token Interceptor
///
/// Catches 401 Unauthorized errors, attempts to refresh the token,
/// and retries the original request with the new token.
///
/// Architecture:
/// - Intercepts 401 responses from the server
/// - Calls the refresh token endpoint
/// - Updates the stored token
/// - Retries the original request
/// - If refresh fails, notifies user and clears session
class RefreshTokenInterceptor extends Interceptor {
  final Dio _dio;
  bool _isRefreshing = false;
  final List<ErrorInterceptorHandler> _failedRequests = [];

  RefreshTokenInterceptor(this._dio);

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final statusCode = err.response?.statusCode;

    // Handle 403 for deleted/deactivated accounts — force logout immediately
    if (statusCode == 403) {
      final data = err.response?.data;
      final message = (data is Map<String, dynamic>) ? (data['message'] ?? '') : '';
      final lowerMessage = message.toString().toLowerCase();

      if (lowerMessage.contains('deleted') ||
          lowerMessage.contains('deactivated') ||
          lowerMessage.contains('no longer exists')) {
        debugPrint('[RefreshToken] Account deleted/deactivated, forcing logout');
        await _handleAccountDeleted(message.toString());
        return handler.next(err);
      }
    }

    // Only handle 401 errors for token refresh
    if (statusCode != 401) {
      return handler.next(err);
    }

    // Don't retry if this is already a refresh token request
    if (err.requestOptions.path.contains('/auth/refresh')) {
      debugPrint('[RefreshToken] Refresh token request failed');
      await _handleRefreshFailure();
      return handler.next(err);
    }

    debugPrint('[RefreshToken] 401 detected, attempting token refresh...');

    try {
      if (_isRefreshing) {
        // If already refreshing, queue this request
        debugPrint('[RefreshToken] Refresh in progress, queuing request');
        _failedRequests.add(handler);
        return;
      }

      _isRefreshing = true;

      // Attempt to refresh token
      final success = await _refreshToken();

      if (success) {
        debugPrint(
            '[RefreshToken] Token refreshed successfully, retrying requests');

        // Retry the failed request that triggered this
        final opts = Options(
          method: err.requestOptions.method,
          headers: err.requestOptions.headers,
        );

        final response = await _dio.request<dynamic>(
          err.requestOptions.path,
          options: opts,
          data: err.requestOptions.data,
          queryParameters: err.requestOptions.queryParameters,
        );

        _isRefreshing = false;
        return handler.resolve(response);
      } else {
        debugPrint('[RefreshToken] Token refresh failed');
        await _handleRefreshFailure();
        _isRefreshing = false;
        return handler.next(err);
      }
    } catch (e) {
      debugPrint('[RefreshToken] Error during token refresh: $e');
      await _handleRefreshFailure();
      _isRefreshing = false;
      return handler.next(err);
    }
  }

  /// Attempt to refresh the authentication token
  Future<bool> _refreshToken() async {
    try {
      final refreshToken = await ApiService.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        debugPrint('[RefreshToken] No refresh token available for refresh');
        return false;
      }

      // Use a clean Dio instance to avoid infinite interceptor loop
      final cleanDio = Dio();
      final response = await cleanDio.post(
        '${_dio.options.baseUrl}/auth/refresh',
        data: {'refresh_token': refreshToken},
        options: Options(
          headers: {'Content-Type': 'application/json'},
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data as Map<String, dynamic>;

        // Extract new tokens
        final newAccessToken = data['access_token'] as String?;
        final newRefreshToken = data['refresh_token'] as String?;

        if (newAccessToken != null && newAccessToken.isNotEmpty) {
          // Save new tokens securely
          await ApiService.saveAuthToken(newAccessToken);
          if (newRefreshToken != null) {
            await ApiService.saveRefreshToken(newRefreshToken);
          }
          debugPrint('[RefreshToken] New tokens saved successfully');
          return true;
        }
      }

      return false;
    } catch (e) {
      debugPrint('[RefreshToken] Refresh token error: $e');
      return false;
    }
  }

  /// Handle refresh token failure (logout user)
  Future<void> _handleRefreshFailure() async {
    debugPrint('[RefreshToken] Refresh failed, clearing session');

    // Clear stored tokens
    await ApiService.deleteAuthToken();

    // Navigate to login screen using direct navigation (not named routes)
    // ignore: use_build_context_synchronously
    final context = AppNavigator.navigatorKey.currentContext;
    if (context != null) {
      try {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        await authProvider.signOut(context: context);
      } catch (e) {
        debugPrint('[RefreshToken] Error during provider signOut: $e');
      }

      // Show localized message
      final localizations = AppLocalizations.of(context);
      final message = localizations?.localeName == 'ar'
          ? 'تم تسجيل الدخول من جهاز آخر أو انتهت صلاحية الجلسة'
          : 'Logged in from another device or session expired';
      AppNavigator.showSnackBar(message, isError: true);

      debugPrint('[RefreshToken] Navigating to LoginScreen');
      // ignore: use_build_context_synchronously
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    } else {
      debugPrint('[RefreshToken] ⚠️ No context available for navigation');
    }
  }

  /// Handle account deleted/deactivated by admin (force logout with specific message)
  Future<void> _handleAccountDeleted(String serverMessage) async {
    debugPrint('[RefreshToken] Account deleted/deactivated, clearing session');

    // Clear stored tokens
    await ApiService.deleteAuthToken();

    // Navigate to login screen
    // ignore: use_build_context_synchronously
    final context = AppNavigator.navigatorKey.currentContext;
    if (context != null) {
      try {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        await authProvider.signOut(context: context);
      } catch (e) {
        debugPrint('[RefreshToken] Error during provider signOut: $e');
      }

      // Show localized message about account deletion
      final localizations = AppLocalizations.of(context);
      final message = localizations?.localeName == 'ar'
          ? 'تم حذف أو تعطيل حسابك. تواصل مع الإدارة للمزيد من المعلومات'
          : 'Your account has been deleted or deactivated. Contact admin for more info';
      AppNavigator.showSnackBar(message, isError: true);

      debugPrint('[RefreshToken] Navigating to LoginScreen (account deleted)');
      // ignore: use_build_context_synchronously
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    } else {
      debugPrint('[RefreshToken] ⚠️ No context available for navigation');
    }
  }
}
