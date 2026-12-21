import 'dart:async';
import 'dart:convert';

import 'package:blyft/controller/network/token_store.dart';
import 'package:blyft/utils/api_config.dart';
import 'package:blyft/utils/logger.dart';
import 'package:http/http.dart' as http;

/// Result of an [ApiClient] call. [data] is the decoded JSON body (or null).
class ApiResult {
  ApiResult(this.statusCode, this.data);

  final int statusCode;
  final dynamic data;

  bool get ok => statusCode >= 200 && statusCode < 300;

  /// Backend error message, if the body has one.
  String? get message =>
      data is Map<String, dynamic> ? data['message'] as String? : null;
}

/// Thrown for network failures and timeouts (no HTTP response at all).
class ApiNetworkException implements Exception {
  ApiNetworkException(this.message);
  final String message;
  @override
  String toString() => 'ApiNetworkException: $message';
}

/// One HTTP client for the whole app.
///
/// * Adds `Authorization: Bearer <token>` from [TokenStore] when [auth] is true.
/// * On 401 it refreshes the session once (`POST /auth/refresh`, refresh-token
///   rotation) and retries the request. Concurrent 401s share one refresh.
/// * If the refresh fails the session is cleared and [onSessionExpired] fires.
class ApiClient {
  ApiClient({
    http.Client? httpClient,
    TokenStore? tokens,
    String? baseUrl,
    this.timeout = const Duration(seconds: 30),
  }) : _http = httpClient ?? http.Client(),
       _tokens = tokens ?? TokenStore.instance,
       _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  static final ApiClient instance = ApiClient();

  final http.Client _http;
  final TokenStore _tokens;
  final String _baseUrl;
  final Duration timeout;

  final _sessionExpired = StreamController<void>.broadcast();
  Future<bool>? _refreshing;

  /// Fires when the session can no longer be refreshed (user must log in).
  Stream<void> get onSessionExpired => _sessionExpired.stream;

  Future<ApiResult> get(
    String path, {
    bool auth = true,
    Map<String, String>? query,
  }) => _send('GET', path, auth: auth, query: query);

  Future<ApiResult> post(
    String path, {
    Object? body,
    bool auth = true,
    Duration? timeout,
  }) => _send('POST', path, body: body, auth: auth, timeout: timeout);

  Future<ApiResult> put(String path, {Object? body, bool auth = true}) =>
      _send('PUT', path, body: body, auth: auth);

  Future<ApiResult> delete(String path, {Object? body, bool auth = true}) =>
      _send('DELETE', path, body: body, auth: auth);

  Future<ApiResult> _send(
    String method,
    String path, {
    Object? body,
    bool auth = true,
    Map<String, String>? query,
    Duration? timeout,
  }) async {
    await _tokens.load();
    var response = await _raw(
      method,
      path,
      body: body,
      auth: auth,
      query: query,
      timeout: timeout,
    );

    if (response.statusCode == 401 && auth && _tokens.refreshToken != null) {
      if (await _refreshSession()) {
        response = await _raw(
          method,
          path,
          body: body,
          auth: auth,
          query: query,
          timeout: timeout,
        );
      }
    }
    return ApiResult(response.statusCode, _decode(response.body));
  }

  Future<http.Response> _raw(
    String method,
    String path, {
    Object? body,
    required bool auth,
    Map<String, String>? query,
    Duration? timeout,
  }) async {
    final uri = Uri.parse('$_baseUrl$path').replace(queryParameters: query);
    final request = http.Request(method, uri)
      ..headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final token = _tokens.accessToken;
    if (auth && token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }

    try {
      final streamed = await _http
          .send(request)
          .timeout(timeout ?? this.timeout);
      return await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiNetworkException('Request timed out: $method $path');
    } on http.ClientException catch (e) {
      throw ApiNetworkException('Network error: ${e.message}');
    }
  }

  /// Single-flight refresh: concurrent callers await the same attempt.
  Future<bool> _refreshSession() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  Future<bool> _doRefresh() async {
    final refreshToken = _tokens.refreshToken;
    if (refreshToken == null) return false;
    try {
      final res = await _raw(
        'POST',
        '/auth/refresh',
        body: {'refreshToken': refreshToken},
        auth: false,
      );
      final data = _decode(res.body);
      if (res.statusCode == 200 && data is Map && data['data'] is Map) {
        await _tokens.save(
          accessToken: data['data']['accessToken'] as String,
          refreshToken: data['data']['refreshToken'] as String?,
        );
        Log.i('<API_CLIENT> session refreshed');
        return true;
      }
      if (res.statusCode == 401 || res.statusCode == 400) {
        Log.w(
          '<API_CLIENT> refresh rejected (${res.statusCode}); session expired',
        );
        await _tokens.clear();
        _sessionExpired.add(null);
      }
      return false;
    } on ApiNetworkException catch (e) {
      // Offline: keep tokens so we can retry later.
      Log.w('<API_CLIENT> refresh failed: ${e.message}');
      return false;
    }
  }

  static dynamic _decode(String body) {
    if (body.isEmpty) return null;
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }
}
