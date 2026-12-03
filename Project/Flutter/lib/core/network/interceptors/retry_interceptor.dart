import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Retry Interceptor with Exponential Backoff
///
/// Automatically retries failed network requests (timeouts, connection errors)
/// up to 3 times with exponential backoff delays.
///
/// Architecture:
/// - Catches network-related errors (timeouts, connection failures)
/// - Retries up to [maxRetries] times (default: 3)
/// - Uses exponential backoff: delay = baseDelay * 2^attempt
/// - Skips retry for non-idempotent methods (POST, PUT, DELETE) unless configured
/// - Logs retry attempts for debugging
class RetryInterceptor extends Interceptor {
  final Dio dio;
  final int maxRetries;
  final Duration baseDelay;
  final Set<String> retryableMethods;

  RetryInterceptor({
    required this.dio,
    this.maxRetries = 3,
    this.baseDelay = const Duration(seconds: 1),
    this.retryableMethods = const {'GET', 'HEAD', 'OPTIONS', 'TRACE'},
  });

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    // Check if this error is retryable
    if (!_isRetryable(err)) {
      return handler.next(err);
    }

    // Check if request options allow retry
    final requestOptions = err.requestOptions;
    final extra = requestOptions.extra;
    final disableRetry = extra['disableRetry'] == true;

    if (disableRetry) {
      debugPrint('[RetryInterceptor] Retry disabled for this request');
      return handler.next(err);
    }

    // Check retry count
    final currentRetry = extra['retryCount'] ?? 0;

    if (currentRetry >= maxRetries) {
      debugPrint(
          '[RetryInterceptor] Max retries ($maxRetries) reached for ${requestOptions.path}');
      return handler.next(err);
    }

    // Calculate delay with exponential backoff
    final delay = _calculateDelay(currentRetry);
    debugPrint(
      '[RetryInterceptor] Retrying request ${requestOptions.path} '
      'attempt ${currentRetry + 1}/$maxRetries in ${delay.inMilliseconds}ms',
    );

    // Wait before retrying
    await Future.delayed(delay);

    try {
      // Clone the request with incremented retry count
      final options = Options(
        method: requestOptions.method,
        headers: requestOptions.headers,
        extra: {
          ...requestOptions.extra,
          'retryCount': currentRetry + 1,
        },
      );

      final response = await dio.request<dynamic>(
        requestOptions.path,
        options: options,
        data: requestOptions.data,
        queryParameters: requestOptions.queryParameters,
      );

      debugPrint(
        '[RetryInterceptor] Request succeeded on retry ${currentRetry + 1}',
      );
      return handler.resolve(response);
    } catch (e) {
      debugPrint(
        '[RetryInterceptor] Retry ${currentRetry + 1} failed for ${requestOptions.path}',
      );
      // If this was the last retry, pass the error
      if (currentRetry + 1 >= maxRetries) {
        return handler.next(err);
      }
      // Otherwise, let the interceptor chain handle it (it will call onError again)
      return handler.next(err);
    }
  }

  /// Check if the error is retryable
  bool _isRetryable(DioException err) {
    // Only retry specific error types
    final retryableErrorTypes = {
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.connectionError,
      DioExceptionType.unknown, // May include network errors
    };

    if (!retryableErrorTypes.contains(err.type)) {
      return false;
    }

    // Only retry idempotent methods by default
    final method = err.requestOptions.method.toUpperCase();
    if (!retryableMethods.contains(method)) {
      debugPrint(
        '[RetryInterceptor] Skipping retry for non-idempotent method: $method',
      );
      return false;
    }

    return true;
  }

  /// Calculate exponential backoff delay
  Duration _calculateDelay(int attempt) {
    // Exponential backoff: baseDelay * 2^attempt
    final multiplier = pow(2, attempt);
    final delay = baseDelay * multiplier;

    // Cap at 30 seconds maximum
    if (delay > const Duration(seconds: 30)) {
      return const Duration(seconds: 30);
    }

    // Add jitter (±25%) to prevent thundering herd
    final jitter = delay * 0.25;
    final randomizedDelay =
        delay + (jitter * (DateTime.now().millisecond % 100 / 100 - 0.5));

    return randomizedDelay > Duration.zero ? randomizedDelay : delay;
  }

  /// Integer power function
  int pow(int base, int exponent) {
    int result = 1;
    for (int i = 0; i < exponent; i++) {
      result *= base;
    }
    return result;
  }
}
