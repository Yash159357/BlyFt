import 'package:blyft/controller/network/api_client.dart';
import 'package:blyft/controller/network/token_store.dart';
import 'package:blyft/utils/logger.dart';

/// Sends chat prompts to the BlyFt backend, which calls Gemini server-side.
///
/// The app no longer holds any Gemini API key: the backend owns the key,
/// the model choice and rate limiting. Requests are authenticated (and the
/// session refreshed when needed) by [ApiClient].
class GeminiFlashService {
  static const Duration _timeout = Duration(seconds: 45);

  Future<String> getFreeResponse(String input) async {
    await TokenStore.instance.load();
    if (!TokenStore.instance.hasSession) {
      throw Exception('Please log in to use the chat assistant');
    }

    final ApiResult response;
    try {
      response = await ApiClient.instance.post(
        '/gemini/generate',
        body: {'input': input},
        timeout: _timeout,
      );
    } on ApiNetworkException catch (e) {
      throw Exception(
        e.message.contains('timed out') ? 'Request timed out' : 'Network error',
      );
    }
    return _processResponse(response);
  }

  String _processResponse(ApiResult response) {
    final body =
        response.data is Map<String, dynamic>
            ? response.data as Map<String, dynamic>
            : null;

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
