/// A source the assistant used; `n` matches the `[n]` markers in the answer.
class ChatCitation {
  const ChatCitation({
    required this.n,
    required this.title,
    required this.sourceName,
    required this.url,
    this.articleId,
  });

  final int n;
  final String title;
  final String sourceName;
  final String url;
  final String? articleId;

  factory ChatCitation.fromJson(Map<String, dynamic> json) => ChatCitation(
    n: (json['n'] as num?)?.toInt() ?? 0,
    title: json['title'] as String? ?? '',
    sourceName: json['sourceName'] as String? ?? '',
    url: json['url'] as String? ?? '',
    articleId: json['articleId'] as String?,
  );
}

/// A one-tap prompt such as "Summarise" or "Both sides".
class ChatAction {
  const ChatAction(this.key, this.label);
  final String key;
  final String label;
}

/// One stored message of a thread.
class ChatTurn {
  const ChatTurn({
    required this.role,
    required this.content,
    this.action,
    this.citations = const [],
    this.followUps = const [],
  });

  final String role;
  final String content;
  final String? action;
  final List<ChatCitation> citations;
  final List<String> followUps;

  bool get isUser => role == 'user';

  factory ChatTurn.fromJson(Map<String, dynamic> json) => ChatTurn(
    role: json['role'] as String? ?? 'assistant',
    content: json['content'] as String? ?? '',
    action: json['action'] as String?,
    citations: [
      for (final c in (json['citations'] as List? ?? const []))
        if (c is Map<String, dynamic>) ChatCitation.fromJson(c),
    ],
    followUps: (json['followUps'] as List? ?? const []).whereType<String>().toList(),
  );
}

class ChatThread {
  const ChatThread({
    required this.id,
    this.messages = const [],
    this.actions = const [],
  });

  final String id;
  final List<ChatTurn> messages;
  final List<ChatAction> actions;

  factory ChatThread.fromJson(Map<String, dynamic> json, {dynamic actions}) =>
      ChatThread(
        id: json['id'] as String,
        messages: [
          for (final m in (json['messages'] as List? ?? const []))
            if (m is Map<String, dynamic>) ChatTurn.fromJson(m),
        ],
        actions: [
          for (final a in (actions as List? ?? const []))
            if (a is Map && a['key'] is String)
              ChatAction(a['key'] as String, (a['label'] ?? a['key']) as String),
        ],
      );
}
