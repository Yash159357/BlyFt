import 'dart:async';
import 'dart:convert';

import 'package:blyft/controller/services/auth_service.dart' as auth;
import 'package:blyft/controller/services/backend_service.dart' as backend;
import 'package:blyft/utils/api_config.dart';
import 'package:blyft/utils/logger.dart';
import 'package:http/http.dart' as http;

/// Sends chat prompts to the BlyFt backend, which calls Gemini server-side.
///
/// The app no longer holds any Gemini API key: the backend owns the key,
/// the model choice and rate limiting. Requests are authenticated with the
/// logged-in user's access token.
class GeminiFlashService {
  static const Duration _timeout = Duration(seconds: 45);

  Future<String> getFreeResponse(String input) async {
    final token =
        auth.AuthService().accessToken ?? backend.ApiService().accessToken;
    if (token == null) {
      throw Exception('Please log in to use the chat assistant');
    }

    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/gemini/generate'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'input': input}),
          )
          .timeout(_timeout);

      return _processResponse(response);
    } on http.ClientException catch (e) {
      throw Exception('Network error: ${e.message}');
    } on TimeoutException {
      throw Exception('Request timed out');
    }
  }

  String _processResponse(http.Response response) {
    Map<String, dynamic>? body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      body = null;
    }

    if (response.statusCode == 200 && body?['success'] == true) {
      final text = body?['data']?['text'];
      if (text is String && text.isNotEmpty) return text;
      throw Exception('Empty response from assistant');
    }

    Log.w(
      '<GEMINI_SERVICE> Backend error ${response.statusCode}: '
      '${body?['error'] ?? body?['message'] ?? 'unknown'}',
    );
    switch (response.statusCode) {
      case 401:
        throw Exception('Session expired, please log in again');
      case 429:
        throw Exception('Too many requests, please wait a moment');
      case 408:
        throw Exception('Request timed out');
      default:
        throw Exception('Assistant is unavailable right now');
    }
  }
}
