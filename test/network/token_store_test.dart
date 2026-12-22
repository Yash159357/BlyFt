import 'package:blyft/controller/network/token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<TokenStore> loaded(Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    final store = TokenStore.forTesting();
    await store.load();
    return store;
  }

  group('hasSignedInBefore', () {
    test('is false on a fresh install', () async {
      final store = await loaded({});
      expect(store.hasSignedInBefore, isFalse);
    });

    test(
      'becomes true after signing up or logging in, and is remembered',
      () async {
        final store = await loaded({});
        await store.save(accessToken: 'a', refreshToken: 'r');
        expect(store.hasSignedInBefore, isTrue);

        // Next launch.
        final next = TokenStore.forTesting();
        await next.load();
        expect(next.hasSignedInBefore, isTrue);
      },
    );

    test('stays true after logout (tokens cleared)', () async {
      final store = await loaded({});
      await store.save(accessToken: 'a', refreshToken: 'r');
      await store.clear();
      expect(store.hasSession, isFalse);
      expect(store.hasSignedInBefore, isTrue);

      final next = TokenStore.forTesting();
      await next.load();
      expect(next.hasSignedInBefore, isTrue);
    });

    test(
      'counts users who were already signed in before the flag existed',
      () async {
        final store = await loaded({'accessToken': 'a', 'refreshToken': 'r'});
        expect(store.hasSignedInBefore, isTrue);

        // …and it survives their next logout.
        await store.clear();
        final next = TokenStore.forTesting();
        await next.load();
        expect(next.hasSignedInBefore, isTrue);
      },
    );
  });
}
