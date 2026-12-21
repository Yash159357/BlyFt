import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:blyft/controller/network/api_client.dart';
import 'package:blyft/controller/network/token_store.dart';
import 'package:blyft/utils/logger.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Android channel the backend targets (`android.notification.channel_id`).
const String newsChannelId = 'blyft_news';

/// Prefix that marks a local-notification payload as a forwarded push.
const String pushPayloadPrefix = 'push:';

/// Background isolate handler. Notification messages are displayed by the
/// OS while the app is in the background, so there is nothing to do here.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {}

/// What a tapped push should open, from its `data` payload.
class PushTarget {
  const PushTarget({required this.route, this.articleId, this.notificationId});

  /// `article`, `for_you` or `home`.
  final String route;
  final String? articleId;
  final String? notificationId;

  static PushTarget fromData(Map<String, dynamic> data) => PushTarget(
    route: (data['route'] as String?) ?? 'home',
    articleId: data['articleId'] as String?,
    notificationId: data['notificationId'] as String?,
  );
}

/// Firebase Cloud Messaging: permission, token registration with the
/// backend (`/api/devices`), foreground display and taps.
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  /// Opens the screen for a tapped notification (set by the app shell).
  void Function(PushTarget target)? onOpen;

  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  FirebaseMessaging get _fm => FirebaseMessaging.instance;
  String? _token;
  String? _registeredFor;
  bool _started = false;
  PushTarget? _pending;

  /// Call once after Firebase.initializeApp. Does not ask for permission.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
      FirebaseMessaging.onMessage.listen(_showForeground);
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(PushTarget.fromData(m.data)));
      _fm.onTokenRefresh.listen((t) {
        _token = t;
        _registeredFor = null;
        registerIfSignedIn();
      });
      // Cold start from a tap: hold it until the home screen is up, or the
      // splash/login redirects would replace the article screen.
      final initial = await _fm.getInitialMessage();
      if (initial != null) _open(PushTarget.fromData(initial.data), defer: true);
    } catch (e) {
      Log.w('<PUSH> start failed: $e');
    }
  }

  /// Ask for permission (Android 13+/iOS) and register this device for the
  /// signed-in user. Safe to call repeatedly; registers once per session.
  Future<void> registerIfSignedIn({String? lang}) async {
    try {
      await TokenStore.instance.load();
      if (!TokenStore.instance.hasSession) return;
      final settings = await _fm.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        Log.i('<PUSH> permission denied');
        return;
      }
      _token ??= await _fm.getToken();
      final token = _token;
      if (token == null) return;
      final session = TokenStore.instance.refreshToken;
      if (_registeredFor == session) return;
      final res = await ApiClient.instance.post('/devices', body: deviceBody(token, lang: lang));
      if (res.ok) {
        _registeredFor = session;
        Log.i('<PUSH> device registered');
      } else {
        Log.w('<PUSH> register failed (${res.statusCode})');
      }
    } catch (e) {
      Log.w('<PUSH> register error: $e');
    }
  }

  @visibleForTesting
  static Map<String, dynamic> deviceBody(String token, {String? lang, DateTime? now}) => {
    'token': token,
    'platform': Platform.isIOS ? 'ios' : 'android',
    if (lang != null) 'lang': lang,
    'utcOffsetMin': (now ?? DateTime.now()).timeZoneOffset.inMinutes,
  };

  /// Call before the session is cleared on logout.
  Future<void> unregister() async {
    final token = _token;
    _registeredFor = null;
    if (token == null) return;
    try {
      await ApiClient.instance.delete('/devices', body: {'token': token});
    } catch (e) {
      Log.w('<PUSH> unregister error: $e');
    }
  }

  /// Show pushes that arrive while the app is open (the OS doesn't).
  Future<void> _showForeground(RemoteMessage m) async {
    final n = m.notification;
    if (n == null) return;
    await _local.show(
      m.messageId.hashCode,
      n.title,
      n.body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          newsChannelId,
          'News alerts',
          channelDescription: 'Breaking news, your daily briefing and story updates',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: '$pushPayloadPrefix${jsonEncode(m.data)}',
    );
  }

  /// A local notification created by [_showForeground] was tapped.
  void handleLocalTap(String payload) {
    if (!payload.startsWith(pushPayloadPrefix)) return;
    try {
      final data = jsonDecode(payload.substring(pushPayloadPrefix.length));
      if (data is Map<String, dynamic>) _open(PushTarget.fromData(data));
    } catch (e) {
      Log.w('<PUSH> bad payload: $e');
    }
  }

  void _open(PushTarget target, {bool defer = false}) {
    final id = target.notificationId;
    if (id != null) {
      unawaited(ApiClient.instance.post('/notifications/$id/opened').catchError((_) => ApiResult(0, null)));
    }
    final handler = onOpen;
    if (handler == null || defer) {
      _pending = target; // delivered by flushPending() from the home screen
    } else {
      handler(target);
    }
  }

  /// Deliver a tap that opened the app from cold start (called by Home).
  void flushPending() {
    final p = _pending;
    _pending = null;
    if (p != null) onOpen?.call(p);
  }
}
