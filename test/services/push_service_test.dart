import 'package:blyft/controller/services/push_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PushTarget reads the backend data payload', () {
    final t = PushTarget.fromData({'route': 'article', 'articleId': 'a1', 'notificationId': 'n1', 'storyId': 's'});
    expect(t.route, 'article');
    expect(t.articleId, 'a1');
    expect(t.notificationId, 'n1');
    expect(PushTarget.fromData({}).route, 'home');
  });

  test('deviceBody sends token, platform, language and UTC offset', () {
    final now = DateTime.now();
    final body = PushService.deviceBody('tok', lang: 'hi', now: now);
    expect(body['token'], 'tok');
    expect(body['platform'], anyOf('android', 'ios'));
    expect(body['lang'], 'hi');
    expect(body['utcOffsetMin'], now.timeZoneOffset.inMinutes);
  });

  test('non-push local payloads are ignored', () {
    PushService.instance.handleLocalTap('bookmark_reminder');
  });
}
