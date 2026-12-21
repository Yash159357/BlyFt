part of 'chat_bloc.dart';

abstract class ChatEvent {}

class InitializeChat extends ChatEvent {
  final Article article;
  /// Reply language (app locale), e.g. "hi".
  final String? lang;
  InitializeChat({required this.article, this.lang}) {
    Log.d('<CHAT_EVENT> InitializeChat created for article: ${article.title}');
  }
}

/// Ask a question, or run a quick [action] (then [message] is its label).
class SendMessage extends ChatEvent {
  final String message;
  final String? action;
  SendMessage({required this.message, this.action}) {
    final preview = message.length > 120 ? '${message.substring(0, 120)}...' : message;
    Log.d('<CHAT_EVENT> SendMessage created: messagePreview="$preview" action=$action');
  }
}

/// Stop the answer that is streaming in; keeps what arrived so far.
class StopGeneration extends ChatEvent {}

/// Start a new thread for the same article.
class ClearChat extends ChatEvent {}
