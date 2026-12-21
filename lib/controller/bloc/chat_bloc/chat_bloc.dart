import 'dart:async';

import 'package:blyft/controller/services/chat_repository.dart';
import 'package:blyft/models/article_model.dart';
import 'package:blyft/models/chat_models.dart';
import 'package:blyft/models/chat_window_model.dart';
import 'package:blyft/models/conversation_model.dart';
import 'package:blyft/utils/logger.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

part 'chat_event.dart';
part 'chat_state.dart';

/// Article chat backed by `/api/chat`: one server thread per article,
/// answers streamed in, with citations, follow-ups and quick actions.
class ChatBloc extends Bloc<ChatEvent, ChatState> {
  ChatBloc({ChatRepository? repository})
    : _repo = repository ?? ChatRepository(),
      super(ChatInitial()) {
    on<InitializeChat>(_onInitializeChat);
    on<SendMessage>(_onSendMessage);
    on<StopGeneration>(_onStop);
    on<ClearChat>(_onClearChat);
  }

  final ChatRepository _repo;
  Article? _article;
  String? _lang;
  Future<ChatThread>? _thread;
  List<ChatAction> _actions = const [];
  StreamSubscription<ChatStreamEvent>? _answer;
  Completer<void>? _answerDone;
  bool _stopped = false;
  /// Bumped by ClearChat so a cancelled answer can't land in the new thread.
  int _generation = 0;

  ChatWindow _window(List<Conversation> conversations) => ChatWindow(
    article: _article!,
    conversations: conversations,
    createdAt: DateTime.now(),
  );

  List<Conversation> get _conversations {
    final s = state;
    if (s is ChatLoaded) return s.chatWindow.conversations;
    if (s is MessageSending) return s.chatWindow.conversations;
    return const [];
  }

  Future<void> _onInitializeChat(InitializeChat event, Emitter<ChatState> emit) async {
    _article = event.article;
    _lang = event.lang;
    emit(ChatLoaded(chatWindow: _window(const [])));
    await _open(emit, fresh: false);
  }

  Future<void> _open(Emitter<ChatState> emit, {required bool fresh}) async {
    final thread = _thread = _repo.openThread(_article!, lang: _lang, fresh: fresh);
    try {
      final t = await thread;
      _actions = t.actions;
      if (state is ChatLoaded) {
        emit(ChatLoaded(chatWindow: _window(toConversations(t.messages)), actions: _actions));
      }
    } catch (e) {
      // Shown when the user sends; they may just be reading.
      Log.w('<CHAT_BLOC> could not open thread: $e');
      if (identical(_thread, thread)) _thread = null;
    }
  }

  /// Pairs stored user/assistant messages into [Conversation]s.
  static List<Conversation> toConversations(List<ChatTurn> messages) {
    final out = <Conversation>[];
    ChatTurn? pending;
    for (final m in messages) {
      if (m.isUser) {
        pending = m;
      } else if (pending != null) {
        out.add(Conversation(
          request: pending.content,
          response: m.content,
          timestamp: DateTime.now(),
          action: pending.action,
          citations: m.citations,
          followUps: m.followUps,
        ));
        pending = null;
      }
    }
    return out;
  }

  Future<void> _onSendMessage(SendMessage event, Emitter<ChatState> emit) async {
    if (state is MessageSending || _article == null) return;
    final history = _conversations;
    var sending = MessageSending(
      chatWindow: _window(history),
      pendingMessage: event.message,
      actions: _actions,
    );
    emit(sending);

    _stopped = false;
    final generation = _generation;
    final done = _answerDone = Completer<void>();
    Object? failure;
    ChatTurn? answer;
    try {
      final thread = await (_thread ??= _repo.openThread(_article!, lang: _lang));
      _actions = thread.actions;
      _answer = _repo
          .send(
            thread.id,
            content: event.action == null ? event.message : null,
            action: event.action,
          )
          .listen(
            (e) {
              switch (e) {
                case ChatSourcesEvent(:final sources):
                  sending = sending.copyWith(sources: sources);
                case ChatDeltaEvent(:final text):
                  sending = sending.copyWith(partial: sending.partial + text);
                case ChatDoneEvent(:final message):
                  answer = message;
              }
              if (!emit.isDone) emit(sending);
            },
            onError: (Object e) {
              failure = e;
              if (!done.isCompleted) done.complete();
            },
            onDone: () {
              if (!done.isCompleted) done.complete();
            },
            cancelOnError: true,
          );
      await done.future;
    } catch (e) {
      failure = e;
    } finally {
      _answer = null;
      _answerDone = null;
    }

    if (generation != _generation || emit.isDone) return;
    final text = answer?.content ?? sending.partial;
    if (failure != null && !_stopped && text.isEmpty) {
      Log.e('<CHAT_BLOC> answer failed: $failure');
      if (failure is ChatException && (failure as ChatException).statusCode == 404) {
        _thread = null; // thread expired on the server; open a new one next time
      }
      emit(ChatError(message: failure.toString()));
      await Future<void>.delayed(const Duration(seconds: 3));
      if (!emit.isDone) {
        emit(ChatLoaded(chatWindow: _window(history), actions: _actions));
      }
      return;
    }
    if (text.isEmpty) {
      emit(ChatLoaded(chatWindow: _window(history), actions: _actions));
      return;
    }
    emit(ChatLoaded(
      chatWindow: _window([
        ...history,
        Conversation(
          request: event.message,
          response: text,
          timestamp: DateTime.now(),
          action: event.action,
          citations: answer?.citations ?? _cited(text, sending.sources),
          followUps: answer?.followUps ?? const [],
          stopped: answer == null,
        ),
      ]),
      actions: _actions,
    ));
  }

  /// For a stopped answer: the streamed sources that its text cites.
  static List<ChatCitation> _cited(String text, List<ChatCitation> sources) =>
      sources.where((s) => text.contains('[${s.n}]')).toList();

  Future<void> _onStop(StopGeneration event, Emitter<ChatState> emit) async {
    _stopped = true;
    unawaited(_answer?.cancel());
    final done = _answerDone;
    if (done != null && !done.isCompleted) done.complete();
  }

  Future<void> _onClearChat(ClearChat event, Emitter<ChatState> emit) async {
    if (_article == null) {
      emit(ChatInitial());
      return;
    }
    _generation++;
    await _onStop(StopGeneration(), emit);
    emit(ChatLoaded(chatWindow: _window(const []), actions: _actions));
    await _open(emit, fresh: true);
  }

  @override
  Future<void> close() async {
    unawaited(_answer?.cancel());
    return super.close();
  }
}
