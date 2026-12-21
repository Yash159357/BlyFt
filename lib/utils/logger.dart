import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

class Log {
  static final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 0,
      errorMethodCount: 8,
      lineLength: 80,
      colors: true,
      printEmojis: false,
      excludeBox: {
        Level.debug: true,
        Level.info: true,
        Level.warning: true,
        Level.error: true,
      },
    ),
    // Release builds only keep warnings and errors.
    level: kReleaseMode ? Level.warning : Level.debug,
  );

  // Patterns for credentials that must never reach device logs.
  static final List<(RegExp, String)> _redactions = [
    // JSON fields holding secrets, e.g. "accessToken":"...", "password": "..."
    (
      RegExp(
        r'"(accessToken|refreshToken|idToken|token|password|newPassword|currentPassword|confirmPassword|otp)"\s*:\s*"[^"]*"',
        caseSensitive: false,
      ),
      r'"$1":"<redacted>"',
    ),
    // Authorization headers
    (RegExp(r'Bearer\s+[A-Za-z0-9._~+/=-]+'), 'Bearer <redacted>'),
    // Any remaining JWT (header.payload.signature)
    (
      RegExp(r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+'),
      '<redacted-jwt>',
    ),
    // Google OAuth access tokens and API keys
    (RegExp(r'ya29\.[A-Za-z0-9._-]+'), '<redacted-google-token>'),
    (RegExp(r'AIza[0-9A-Za-z_-]{35}'), '<redacted-api-key>'),
  ];

  /// Removes tokens, API keys and passwords from [message].
  @visibleForTesting
  static String redact(String message) {
    var out = message;
    for (final (pattern, replacement) in _redactions) {
      out = out.replaceAllMapped(pattern, (m) {
        // Support $1 back-reference in the replacement.
        return replacement.replaceAllMapped(
          RegExp(r'\$(\d)'),
          (r) => m.group(int.parse(r.group(1)!)) ?? '',
        );
      });
    }
    return out;
  }

  static void d(String message) {
    _logger.d("[${DateTime.now()}] [DEBUG] ${redact(message)}");
  }

  static void e(String message, [dynamic error, StackTrace? stackTrace]) {
    _logger.e(
      "[${DateTime.now()}] [ERROR] ${redact(message)}",
      error: error == null ? null : redact(error.toString()),
      stackTrace: stackTrace,
    );
  }

  static void w(String message) {
    _logger.w("[${DateTime.now()}] [WARNING] ${redact(message)}");
  }

  static void i(String message) {
    _logger.i("[${DateTime.now()}] [INFO] ${redact(message)}");
  }
}
