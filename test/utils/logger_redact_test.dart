import 'package:blyft/utils/logger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const jwt =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ1c2VySWQiOiIxMjMifQ.sig-part_123';

  group('Log.redact', () {
    test('redacts Bearer authorization headers', () {
      final out = Log.redact('headers: {"Authorization": "Bearer $jwt"}');
      expect(out, contains('Bearer <redacted>'));
      expect(out, isNot(contains('eyJ')));
    });

    test('redacts token and password fields in JSON bodies', () {
      final out = Log.redact(
        'body: {"success":true,"data":{"accessToken":"$jwt",'
        '"refreshToken": "abc.def.ghi","user":{"email":"a@b.com"}},'
        '"password":"hunter2"}',
      );
      expect(out, contains('"accessToken":"<redacted>"'));
      expect(out, contains('"refreshToken":"<redacted>"'));
      expect(out, contains('"password":"<redacted>"'));
      expect(out, isNot(contains('hunter2')));
      // Non-secret fields stay readable for debugging.
      expect(out, contains('"email":"a@b.com"'));
    });

    test('redacts bare JWTs, Google tokens and API keys', () {
      final out = Log.redact(
        'jwt=$jwt google=ya29.a0AfB_byC-123 key=AIzaSyA1234567890abcdefghijklmnopqrstuv',
      );
      expect(out, contains('<redacted-jwt>'));
      expect(out, contains('<redacted-google-token>'));
      expect(out, contains('<redacted-api-key>'));
      expect(out, isNot(contains('ya29.')));
      expect(out, isNot(contains('AIzaSy')));
    });

    test('leaves ordinary messages untouched', () {
      const msg = '<NEWS_SCROLL_BLOC> Finished fetch: received 7 articles';
      expect(Log.redact(msg), msg);
    });
  });
}
