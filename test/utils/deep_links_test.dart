import 'package:blyft/utils/deep_links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads the id from web and custom-scheme share links', () {
    expect(
      sharedArticleId(
        Uri.parse(
          'https://brevity-backend-khaki.vercel.app/n/66f0a1b2c3d4e5f601234567',
        ),
      ),
      '66f0a1b2c3d4e5f601234567',
    );
    expect(
      sharedArticleId(Uri.parse('https://x.app/n/abc?utm_source=wa')),
      'abc',
    );
    expect(sharedArticleId(Uri.parse('blyft://share?id=abc123')), 'abc123');
  });

  test('ignores anything else', () {
    expect(sharedArticleId(Uri.parse('https://x.app/')), isNull);
    expect(sharedArticleId(Uri.parse('https://x.app/n/')), isNull);
    expect(sharedArticleId(Uri.parse('https://x.app/n/a/b')), isNull);
    expect(sharedArticleId(Uri.parse('https://x.app/api/news/abc')), isNull);
    expect(sharedArticleId(Uri.parse('blyft://share')), isNull);
    expect(sharedArticleId(Uri.parse('blyft://share?id=a%20b')), isNull);
    expect(sharedArticleId(Uri.parse('ftp://x.app/n/abc')), isNull);
  });

  test('builds the web share URL from the API base', () {
    expect(
      shareUrlForArticle(
        'abc',
        apiBaseUrl: 'https://brevity-backend-khaki.vercel.app/api',
      ),
      'https://brevity-backend-khaki.vercel.app/n/abc',
    );
    expect(
      shareUrlForArticle('abc', apiBaseUrl: 'http://10.0.2.2:4000/api'),
      'http://10.0.2.2:4000/n/abc',
    );
  });
}
