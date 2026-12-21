import 'dart:async';
import 'dart:convert';

import 'package:blyft/controller/network/api_client.dart';
import 'package:blyft/controller/network/sse.dart';
import 'package:blyft/models/article_model.dart';
import 'package:blyft/models/chat_models.dart';

class ChatException implements Exception {
  ChatException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

/// What a streamed answer sends, in order: sources, deltas, done.
sealed class ChatStreamEvent {
  const ChatStreamEvent();
}

class ChatSourcesEvent extends ChatStreamEvent {
  const ChatSourcesEvent(this.sources);
  final List<ChatCitation> sources;
}

class ChatDeltaEvent extends ChatStreamEvent {
  const ChatDeltaEvent(this.text);
  final String text;
}

class ChatDoneEvent extends ChatStreamEvent {
  const ChatDoneEvent(this.message);
  final ChatTurn message;
}

/// Article chat on the backend (`/api/chat`): threads are stored per user,
/// answers are grounded in the article and other coverage, and stream as SSE.
class ChatRepository {
  ChatRepository({ApiClient? client}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  /// Opens (or reuses, within 24 h) the thread for [article].
  /// [fresh] starts a new thread even if one exists.
  Future<ChatThread> openThread(
    Article article, {
    String? lang,
    bool fresh = false,
  }) async {
    final ApiResult res;
    try {
      res = await _api.post(
        '/chat/threads',
        body: {
          if (article.id != null) 'articleId': article.id,
          'article': {
            'title': article.title,
            'description': article.description,
            'content': article.content,
            'sourceName': article.sourceName,
            'url': article.url,
            'urlToImage': article.urlToImage,
            'publishedAt': article.publishedAt.toIso8601String(),
            if (article.lang != null) 'lang': article.lang,
          },
          if (lang != null) 'lang': lang,
          if (fresh) 'fresh': true,
        },
      );
    } on ApiNetworkException catch (e) {
      throw ChatException(e.message);
    }
    final data = res.data is Map ? res.data['data'] : null;
    if (!res.ok || data is! Map || data['thread'] is! Map) {
      throw ChatException(
        res.message ?? 'Could not start the chat (${res.statusCode})',
        statusCode: res.statusCode,
      );
    }
    return ChatThread.fromJson(
      data['thread'] as Map<String, dynamic>,
      actions: data['actions'],
    );
  }

  /// Asks a question ([content]) or runs a quick [action] in [threadId].
  /// Errors (including a streamed `error` event) are thrown as
  /// [ChatException]. Cancel the subscription to stop generating.
  Stream<ChatStreamEvent> send(
    String threadId, {
    String? content,
    String? action,
  }) {
    assert((content == null) != (action == null));
    // A transformer rather than `async*`: cancelling must reach the HTTP
    // stream at once, even while waiting for the next chunk.
    return _api
        .postStream(
          '/chat/threads/$threadId/messages',
          body: {
            if (content != null) 'content': content,
            if (action != null) 'action': action,
          },
        )
        .transform(
          StreamTransformer<SseEvent, ChatStreamEvent>.fromHandlers(
            handleData: (e, sink) {
              try {
                final ev = parseEvent(e);
                if (ev != null) sink.add(ev);
              } catch (err, st) {
                sink.addError(err, st);
              }
            },
            handleError: (err, st, sink) {
              if (err is ApiHttpException) {
                sink.addError(ChatException(err.message, statusCode: err.statusCode), st);
              } else if (err is ApiNetworkException) {
                sink.addError(ChatException(err.message), st);
              } else {
                sink.addError(err, st);
              }
            },
          ),
        );
  }

  /// Maps one SSE event to a [ChatStreamEvent]; throws on `error`.
  static ChatStreamEvent? parseEvent(SseEvent e) {
    final dynamic data;
    try {
      data = jsonDecode(e.data);
    } on FormatException {
      return null;
    }
    switch (e.event) {
      case 'sources':
        return ChatSourcesEvent([
          for (final s in (data as List? ?? const []))
            if (s is Map<String, dynamic>) ChatCitation.fromJson(s),
        ]);
      case 'delta':
        final text = data is Map ? data['text'] : null;
        return text is String && text.isNotEmpty ? ChatDeltaEvent(text) : null;
      case 'done':
        return ChatDoneEvent(ChatTurn.fromJson(data['message'] as Map<String, dynamic>));
      case 'error':
        throw ChatException(
          (data is Map ? data['message'] as String? : null) ?? 'The assistant is unavailable right now',
          statusCode: data is Map ? data['status'] as int? : null,
        );
      case 'json':
        // Server answered without streaming: {success, data: {message}} or an error body.
        if (data is Map && data['success'] == true && data['data']?['message'] is Map) {
          return ChatDoneEvent(ChatTurn.fromJson(data['data']['message'] as Map<String, dynamic>));
        }
        throw ChatException(
          (data is Map ? data['message'] as String? : null) ?? 'The assistant is unavailable right now',
        );
    }
    return null;
  }
}
