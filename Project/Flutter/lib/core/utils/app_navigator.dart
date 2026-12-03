import 'package:flutter/material.dart';

/// Global Navigator Service
///
/// Provides context-independent navigation and SnackBar functionality
/// for use in services, BLoCs, and other non-UI classes.
///
/// Usage:
/// ```dart
/// // From any service or BLoC
/// AppNavigator.showSnackBar('Operation successful');
/// AppNavigator.showSnackBar('Error occurred', isError: true);
/// ```
class AppNavigator {
  /// Global navigator key for context-independent operations
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  /// Show a SnackBar without requiring BuildContext
  ///
  /// Parameters:
  /// - [message]: The message to display
  /// - [isError]: If true, shows red error SnackBar; otherwise green success
  /// - [duration]: How long to show the SnackBar (default: 3s for success, 5s for error)
  static void showSnackBar(
    String message, {
    bool isError = false,
    Duration? duration,
  }) {
    final context = navigatorKey.currentContext;
    if (context == null) {
      debugPrint(
          '[AppNavigator] Warning: No navigator context available. Cannot show SnackBar.');
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        duration: duration ??
            (isError ? const Duration(seconds: 5) : const Duration(seconds: 3)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  /// Navigate to a named route
  static Future<T?> pushNamed<T>(String routeName, {Object? arguments}) async {
    return navigatorKey.currentState?.pushNamed<T>(
      routeName,
      arguments: arguments,
    );
  }

  /// Pop the current route
  static void pop<T>([T? result]) {
    navigatorKey.currentState?.pop<T>(result);
  }

  /// Navigate and replace current route
  static Future<T?> pushReplacementNamed<T, TO>(String routeName,
      {Object? arguments}) async {
    return navigatorKey.currentState?.pushReplacementNamed<T, TO>(
      routeName,
      arguments: arguments,
    );
  }

  /// Navigate and clear stack
  static Future<T?> pushNamedAndRemoveUntil<T>(
    String routeName, {
    Object? arguments,
  }) async {
    return navigatorKey.currentState?.pushNamedAndRemoveUntil<T>(
      routeName,
      (route) => false,
      arguments: arguments,
    );
  }

  /// Check if we can pop (not at root)
  static bool canPop() {
    return navigatorKey.currentState?.canPop() ?? false;
  }
}
