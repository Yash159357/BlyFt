import 'dart:async';
import 'dart:convert';

import 'package:blyft/controller/bloc/chat_bloc/chat_bloc.dart';
import 'package:blyft/controller/network/api_client.dart';
import 'package:blyft/controller/network/sse.dart';
import 'package:blyft/controller/network/token_store.dart';
import 'package:blyft/controller/services/chat_repository.dart';
import 'package:blyft/models/article_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final article = Article(
  id: 'a1',
  title: 'ISRO launch',
  description: 'D',
  url: 'https://x/1',
  urlToImage: '',
  publishedAt: DateTime(2026, 12, 22),
  sourceName: 'S',
  author: 'A',
  content: 'C',
  timeAgo: '1h',
);

String sse(List<List<Object>> events) =>
    events.map((e) => 'event: ${e[0]}\ndata: ${jsonEncode(e[1])}\n\n').join();

const threadJson = {
  'success': true,
  'data': {
    'thread': {
      'id': 't1',
      'messages': [
        {'role': 'user', 'content': 'Who?', 'action': null},
        {
          'role': 'assistant',
          'content': 'ISRO [1].',
          'citations': [
            {'n': 1, 'title': 'T', 'sourceName': 'The Hindu', 'url': 'https://h/1'},
          ],
          'followUps': ['When?'],
        },
      ],
    },
    'actions': [
      {'key': 'summarize', 'label': 'Summarise this article'},
    ],
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('parseSse', () {
    test('events, multi-line data, comments, CRLF and no trailing blank line', () async {
      final lines = Stream.fromIterable([
        ': ping',
        'event: delta',
        'data: {"text":"a"}',
        '',
        'data: line1\r',
        'data: line2',
        '',
        'event: done',
        'data: {}',
      ]);
      final out = await parseSse(lines).toList();
      expect(out.map((e) => e.event), ['delta', 'message', 'done']);
      expect(out[1].data, 'line1\nline2');
    });
  });

  late List<http.BaseRequest> requests;
  late String streamBody;
  late int streamStatus;
  late String streamType;

  ApiClient client() {
    SharedPreferences.setMockInitialValues({'accessToken': 'a', 'refreshToken': 'r'});
    return ApiClient(
      baseUrl: 'https://api.test/api',
      tokens: TokenStore.forTesting(),
      httpClient: MockClient.streaming((req, body) async {
        requests.add(req);
        if (req.url.path.endsWith('/threads')) {
          return http.StreamedResponse(
            Stream.value(utf8.encode(jsonEncode(threadJson))),
            201,
            headers: {'content-type': 'application/json'},
          );
        }
        // Split the body into small chunks, as a real stream would arrive.
        final bytes = utf8.encode(streamBody);
        final chunks = [
          for (var i = 0; i < bytes.length; i += 7)
            bytes.sublist(i, i + 7 > bytes.length ? bytes.length : i + 7),
        ];
        return http.StreamedResponse(
          Stream.fromIterable(chunks),
          streamStatus,
          headers: {'content-type': streamType},
        );
      }),
    );
  }

  setUp(() {
    requests = [];
    streamStatus = 200;
    streamType = 'text/event-stream; charset=utf-8';
    streamBody = sse([
      ['sources', [{'n': 1, 'title': 'T', 'sourceName': 'NDTV', 'url': 'https://n/1'}]],
      ['delta', {'text': 'Hello '}],
      ['delta', {'text': 'वर्ल्ड [1]'}],
      ['done', {'message': {'role': 'assistant', 'content': 'Hello वर्ल्ड [1]', 'citations': [{'n': 1, 'title': 'T', 'sourceName': 'NDTV', 'url': 'https://n/1'}], 'followUps': ['Why?']}, 'cached': false}],
    ]);
  });

  group('ChatRepository', () {
    test('openThread sends article + lang and parses history and actions', () async {
      final repo = ChatRepository(client: client());
      final t = await repo.openThread(article, lang: 'hi');
      expect(t.id, 't1');
      expect(t.messages.length, 2);
      expect(t.messages[1].citations.single.sourceName, 'The Hindu');
      expect(t.actions.single.key, 'summarize');
      final body = jsonDecode((requests.single as http.Request).body);
      expect(body['articleId'], 'a1');
      expect(body['lang'], 'hi');
      expect(body['article']['url'], 'https://x/1');
    });

    test('send streams sources, deltas (UTF-8 across chunks) and done', () async {
      final events = await ChatRepository(client: client()).send('t1', content: 'Hi').toList();
      expect(events[0], isA<ChatSourcesEvent>());
      final text = events.whereType<ChatDeltaEvent>().map((e) => e.text).join();
      expect(text, 'Hello वर्ल्ड [1]');
      final done = events.last as ChatDoneEvent;
      expect(done.message.followUps, ['Why?']);
      expect(requests.single.headers['Accept'], 'text/event-stream');
      expect(requests.single.headers['Authorization'], 'Bearer a');
    });

    test('a streamed error event throws ChatException with status', () async {
      streamBody = sse([
        ['error', {'status': 429, 'message': 'Daily chat limit reached'}],
      ]);
      expect(
        ChatRepository(client: client()).send('t1', content: 'Hi').toList(),
        throwsA(isA<ChatException>().having((e) => e.statusCode, 'status', 429)),
      );
    });

    test('HTTP error before streaming throws ChatException', () async {
      streamStatus = 404;
      streamType = 'application/json';
      streamBody = jsonEncode({'success': false, 'message': 'Thread not found'});
      expect(
        ChatRepository(client: client()).send('t1', content: 'Hi').toList(),
        throwsA(isA<ChatException>().having((e) => e.message, 'message', 'Thread not found')),
      );
    });

    test('non-streamed JSON answer becomes one done event', () async {
      streamType = 'application/json';
      streamBody = jsonEncode({
        'success': true,
        'data': {'message': {'role': 'assistant', 'content': 'Plain'}},
      });
      final events = await ChatRepository(client: client()).send('t1', action: 'summarize').toList();
      expect((events.single as ChatDoneEvent).message.content, 'Plain');
    });
  });

  group('ChatBloc', () {
    Future<ChatLoaded> loaded(ChatBloc bloc, {int conversations = 1}) async =>
        await bloc.stream.firstWhere(
              (s) => s is ChatLoaded && s.chatWindow.conversations.length == conversations,
            )
            as ChatLoaded;

    test('loads history, then streams an answer into a new conversation', () async {
      final bloc = ChatBloc(repository: ChatRepository(client: client()));
      bloc.add(InitializeChat(article: article, lang: 'en'));
      final first = await loaded(bloc);
      expect(first.actions.single.key, 'summarize');
      expect(first.followUps, ['When?']);

      final partials = <String>[];
      final sub = bloc.stream.listen((s) {
        if (s is MessageSending) partials.add(s.partial);
      });
      bloc.add(SendMessage(message: 'Hi'));
      final after = await loaded(bloc, conversations: 2);
      await sub.cancel();

      expect(partials.first, '');
      expect(partials.last, 'Hello वर्ल्ड [1]');
      final c = after.chatWindow.conversations.last;
      expect(c.request, 'Hi');
      expect(c.citations.single.sourceName, 'NDTV');
      expect(c.followUps, ['Why?']);
      expect(c.stopped, isFalse);
      await bloc.close();
    });

    test('an action sends {action}, not content', () async {
      final bloc = ChatBloc(repository: ChatRepository(client: client()));
      bloc.add(InitializeChat(article: article));
      await loaded(bloc);
      bloc.add(SendMessage(message: 'Summarise', action: 'summarize'));
      await loaded(bloc, conversations: 2);
      final body = jsonDecode((requests.last as http.Request).body);
      expect(body, {'action': 'summarize'});
      await bloc.close();
    });

    test('errors show ChatError, then restore the conversation', () async {
      streamBody = sse([
        ['error', {'status': 502, 'message': 'The assistant is unavailable right now'}],
      ]);
      final bloc = ChatBloc(repository: ChatRepository(client: client()));
      bloc.add(InitializeChat(article: article));
      await loaded(bloc);
      bloc.add(SendMessage(message: 'Hi'));
      final err = await bloc.stream.firstWhere((s) => s is ChatError) as ChatError;
      expect(err.message, contains('unavailable'));
      final restored = await bloc.stream.first.timeout(const Duration(seconds: 6));
      expect(restored, isA<ChatLoaded>());
      expect((restored as ChatLoaded).chatWindow.conversations.length, 1);
      await bloc.close();
    });
  });

  group('stop', () {
    test('StopGeneration keeps the partial answer, marked stopped', () async {
      final controller = StreamController<List<int>>();
      SharedPreferences.setMockInitialValues({'accessToken': 'a', 'refreshToken': 'r'});
      final api = ApiClient(
        baseUrl: 'https://api.test/api',
        tokens: TokenStore.forTesting(),
        httpClient: MockClient.streaming((req, body) async {
          if (req.url.path.endsWith('/threads')) {
            return http.StreamedResponse(
              Stream.value(utf8.encode(jsonEncode(threadJson))),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.StreamedResponse(controller.stream, 200, headers: {'content-type': 'text/event-stream'});
        }),
      );
      final bloc = ChatBloc(repository: ChatRepository(client: api));
      bloc.add(InitializeChat(article: article));
      await bloc.stream.firstWhere((s) => s is ChatLoaded && s.actions.isNotEmpty);

      bloc.add(SendMessage(message: 'Hi'));
      controller.add(utf8.encode(sse([
        ['sources', [{'n': 1, 'title': 'T', 'sourceName': 'NDTV', 'url': 'https://n/1'}]],
        ['delta', {'text': 'Partial [1]'}],
      ])));
      await bloc.stream.firstWhere((s) => s is MessageSending && s.partial.isNotEmpty);
      bloc.add(StopGeneration());
      final after = await bloc.stream.firstWhere(
            (s) => s is ChatLoaded && s.chatWindow.conversations.length == 2,
          )
          as ChatLoaded;
      final c = after.chatWindow.conversations.last;
      expect(c.response, 'Partial [1]');
      expect(c.stopped, isTrue);
      expect(c.citations.single.n, 1);
      expect(controller.hasListener, isFalse); // connection released
      await bloc.close();
      await controller.close();
    });
  });
}
