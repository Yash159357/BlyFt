part of 'chat_bloc.dart';

abstract class ChatState {}

class ChatInitial extends ChatState {}

class ChatLoading extends ChatState {}

class ChatLoaded extends ChatState {
  final ChatWindow chatWindow;
  /// Quick actions offered by the server (empty until the thread is open).
  final List<ChatAction> actions;
  final bool shouldAnimateLatest;

  ChatLoaded({
    required this.chatWindow,
    this.actions = const [],
    this.shouldAnimateLatest = false,
  });

  /// Follow-up suggestions of the latest answer.
  List<String> get followUps =>
      chatWindow.conversations.isEmpty ? const [] : chatWindow.conversations.last.followUps;
}

class ChatError extends ChatState {
  final String message;
  ChatError({required this.message}) {
    Log.e('<CHAT_STATE> ChatError created: $message');
  }
}

/// An answer is on its way: [partial] grows as text streams in.
class MessageSending extends ChatState {
  final ChatWindow chatWindow;
  final String pendingMessage;
  final String partial;
  final List<ChatCitation> sources;
  final List<ChatAction> actions;

  MessageSending({
    required this.chatWindow,
    required this.pendingMessage,
    this.partial = '',
    this.sources = const [],
    this.actions = const [],
  });

  MessageSending copyWith({String? partial, List<ChatCitation>? sources}) => MessageSending(
    chatWindow: chatWindow,
    pendingMessage: pendingMessage,
    partial: partial ?? this.partial,
    sources: sources ?? this.sources,
    actions: actions,
  );
}
