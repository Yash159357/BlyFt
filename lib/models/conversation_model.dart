import 'package:blyft/models/chat_models.dart';

class Conversation {
  final String request;
  final String response;
  final DateTime timestamp;
  /// Quick action key when the request was a one-tap action.
  final String? action;
  final List<ChatCitation> citations;
  final List<String> followUps;
  /// True when the user stopped the answer before it finished.
  final bool stopped;

  Conversation({
    required this.request,
    required this.response,
    required this.timestamp,
    this.action,
    this.citations = const [],
    this.followUps = const [],
    this.stopped = false,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
        request: json['request'],
        response: json['response'],
        timestamp: DateTime.parse(json['timestamp']),
      );

  Map<String, dynamic> toJson() => {
        'request': request,
        'response': response,
        'timestamp': timestamp.toIso8601String(),
      };
}

