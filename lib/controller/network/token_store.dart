import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Single source of truth for the session's access and refresh tokens.
///
/// Every service reads tokens from here (via [ApiClient]) so a token refreshed
/// in one place is immediately used everywhere.
class TokenStore {
  TokenStore._();
  static final TokenStore instance = TokenStore._();

  /// A fresh, unloaded store (tests only; the app uses [instance]).
  @visibleForTesting
  factory TokenStore.forTesting() => TokenStore._();

  static const accessKey = 'accessToken';
  static const refreshKey = 'refreshToken';
  // Older builds stored the refresh token under this key (backend_service).
  static const _legacyRefreshKey = 'refresh_token';

  String? _accessToken;
  String? _refreshToken;
  bool _loaded = false;

  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;
  bool get hasSession => _accessToken != null && _accessToken!.isNotEmpty;

  /// Load tokens from disk once; later calls are no-ops.
  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _accessToken = prefs.getString(accessKey);
    _refreshToken =
        prefs.getString(refreshKey) ?? prefs.getString(_legacyRefreshKey);
    if (_refreshToken != null && !prefs.containsKey(refreshKey)) {
      await prefs.setString(refreshKey, _refreshToken!);
      await prefs.remove(_legacyRefreshKey);
    }
    _loaded = true;
  }

  /// Persist a new token pair. A null [refreshToken] keeps the current one.
  Future<void> save({required String accessToken, String? refreshToken}) async {
    _accessToken = accessToken;
    if (refreshToken != null) _refreshToken = refreshToken;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(accessKey, accessToken);
    if (refreshToken != null) await prefs.setString(refreshKey, refreshToken);
  }

  Future<void> clear() async {
    _accessToken = null;
    _refreshToken = null;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(accessKey);
    await prefs.remove(refreshKey);
    await prefs.remove(_legacyRefreshKey);
  }
}
