import 'dart:async';

import 'package:blyft/controller/network/api_client.dart';
import 'package:blyft/controller/network/token_store.dart';
import 'package:blyft/models/article_model.dart';
import 'package:blyft/utils/logger.dart';
import 'package:flutter/widgets.dart';

/// Collects reading signals and sends them to `POST /api/events` in batches,
/// where they personalise the For You feed.
///
/// Likes, dislikes and bookmarks are NOT sent from here: the backend records
/// those itself when the reaction/bookmark endpoints are called.
///
/// Batches are flushed every [flushInterval], when [maxBatch] events are
/// queued, and when the app goes to the background. Failed batches are kept
/// (up to [maxQueue]) and retried on the next flush.
class EventTracker with WidgetsBindingObserver {
  EventTracker._({ApiClient? client, TokenStore? tokens})
    : _client = client,
      _tokens = tokens;

  static final EventTracker instance = EventTracker._();

  @visibleForTesting
  factory EventTracker.forTesting({required ApiClient client, required TokenStore tokens}) =>
      EventTracker._(client: client, tokens: tokens);

  static const Duration flushInterval = Duration(seconds: 20);
  static const int maxBatch = 25;
  static const int maxQueue = 200;
  /// Views shorter than this are scroll-past noise, not "skips".
  static const Duration minView = Duration(milliseconds: 300);

  final ApiClient? _client;
  final TokenStore? _tokens;
  final List<Map<String, dynamic>> _queue = [];
  Timer? _timer;
  bool _flushing = false;
  bool _started = false;

  ApiClient get _api => _client ?? ApiClient.instance;
  TokenStore get _store => _tokens ?? TokenStore.instance;

  @visibleForTesting
  List<Map<String, dynamic>> get pending => List.unmodifiable(_queue);

  /// Call once at startup.
  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(flushInterval, (_) => flush());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      flush();
    }
  }

  /// A card was on screen for [dwell].
  void trackView(Article article, Duration dwell) {
    if (dwell < minView) return;
    _add(article, 'view', dwellMs: dwell.inMilliseconds);
  }

  void trackShare(Article article) => _add(article, 'share');

  void trackReadFull(Article article) => _add(article, 'read_full');

  /// Stop showing this publisher (hard filter on the server).
  void hideSource(Article article) => _add(article, 'hide_source', flushNow: true);

  /// Show less of this topic (mutes the category on the server).
  void notInterested(Article article) => _add(article, 'not_interested', flushNow: true);

  void _add(Article article, String type, {int? dwellMs, bool flushNow = false}) {
    if (article.url.isEmpty && article.id == null) return;
    _queue.add({
      if (article.id != null) 'articleId': article.id else 'url': article.url,
      'type': type,
      if (dwellMs != null) 'dwellMs': dwellMs,
      'at': DateTime.now().toUtc().toIso8601String(),
    });
    if (_queue.length > maxQueue) _queue.removeRange(0, _queue.length - maxQueue);
    if (flushNow || _queue.length >= maxBatch) flush();
  }

  /// Send queued events. Safe to call any time; concurrent calls coalesce.
  Future<void> flush() async {
    if (_flushing || _queue.isEmpty) return;
    _flushing = true;
    try {
      await _store.load();
      if (!_store.hasSession) return; // keep them until the user logs in
      while (_queue.isNotEmpty) {
        final batch = _queue.take(maxBatch).toList();
        final res = await _api.post('/events', body: {'events': batch});
        if (res.statusCode == 400 || res.ok) {
          // 400 = the server rejected this batch's content; retrying won't help.
          _queue.removeRange(0, batch.length);
        } else {
          Log.w('<EVENTS> flush failed (${res.statusCode}), will retry');
          break;
        }
      }
    } on ApiNetworkException catch (e) {
      Log.w('<EVENTS> offline, will retry: ${e.message}');
    } catch (e) {
      Log.e('<EVENTS> flush error: $e');
    } finally {
      _flushing = false;
    }
  }

  @visibleForTesting
  void reset() {
    _queue.clear();
    _timer?.cancel();
    _timer = null;
    if (_started) WidgetsBinding.instance.removeObserver(this);
    _started = false;
  }
}
