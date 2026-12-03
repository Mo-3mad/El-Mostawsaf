import 'package:dio/dio.dart';

/// Security Headers Interceptor
///
/// Injects standard security headers into every outgoing HTTP request
/// to protect against common web vulnerabilities.
///
/// Headers added:
/// - X-Content-Type-Options: nosniff (prevents MIME-type sniffing)
/// - X-Frame-Options: DENY (prevents clickjacking)
/// - Strict-Transport-Security: max-age=31536000; includeSubDomains (enforces HTTPS)
///
/// These headers protect the API gateway even though the client is mobile,
/// as they ensure proper security handling at the server level.
///
/// Usage:
/// ```dart
/// dio.interceptors.add(SecurityHeadersInterceptor());
/// ```
class SecurityHeadersInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // Prevent MIME-type sniffing attacks
    options.headers['X-Content-Type-Options'] = 'nosniff';

    // Prevent clickjacking by denying framing
    options.headers['X-Frame-Options'] = 'DENY';

    // Enforce HTTPS for 1 year including subdomains
    options.headers['Strict-Transport-Security'] =
        'max-age=31536000; includeSubDomains';

    // Additional security headers
    options.headers['X-XSS-Protection'] = '1; mode=block';
    options.headers['Cache-Control'] = 'no-store, no-cache, must-revalidate';
    options.headers['Pragma'] = 'no-cache';

    return handler.next(options);
  }
}
