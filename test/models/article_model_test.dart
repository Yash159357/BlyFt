import 'package:blyft/models/article_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Article.fromJson reads backend metadata and reason', () {
    final a = Article.fromJson({
      'id': 'a1',
      'storyId': 's1',
      'category': 'sports',
      'lang': 'en',
      'title': 'T',
      'url': 'https://x',
      'publishedAt': '2026-12-22T10:00:00Z',
      'source': {'name': 'NDTV'},
      'reason': {'type': 'entity', 'label': 'Virat Kohli', 'text': 'Because you follow Virat Kohli'},
    });
    expect(a.id, 'a1');
    expect(a.storyId, 's1');
    expect(a.sourceName, 'NDTV');
    expect(a.reason?.text, 'Because you follow Virat Kohli');
    expect(a.toJson()['id'], 'a1');
  });

  test('Article.fromJson tolerates old payloads (no metadata)', () {
    final a = Article.fromJson({'title': 'T', 'url': 'https://x', 'sourceName': 'S'});
    expect(a.id, isNull);
    expect(a.reason, isNull);
    expect(a.toJson().containsKey('id'), isFalse);
    expect(ArticleReason.fromJson({'type': 'x'}), isNull);
  });
}
