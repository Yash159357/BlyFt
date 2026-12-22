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
  // Set once anyone signs up or logs in on this device; never cleared (not on
  // logout either), so the sign-in screen knows whether to open on Login.
  static const signedInBeforeKey = 'has_signed_in_before';

  String? _accessToken;
  String? _refreshToken;
  bool _loaded = false;
  bool _signedInBefore = false;

  /// True if this device has signed up or logged in before. Read after
  /// [load] (the app calls it at start-up), so it can be used synchronously.
  bool get hasSignedInBefore => _signedInBefore;

  @visibleForTesting
  set hasSignedInBefore(bool value) => _signedInBefore = value;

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
    // Someone who is already signed in (from before this flag existed) counts.
    _signedInBefore = prefs.getBool(signedInBeforeKey) ?? hasSession;
    if (_signedInBefore && !prefs.containsKey(signedInBeforeKey)) {
      await prefs.setBool(signedInBeforeKey, true);
    }
    _loaded = true;
  }

  /// Persist a new token pair. A null [refreshToken] keeps the current one.
  Future<void> save({required String accessToken, String? refreshToken}) async {
    _accessToken = accessToken;
    if (refreshToken != null) _refreshToken = refreshToken;
    _loaded = true;
    _signedInBefore = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(signedInBeforeKey, true);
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
