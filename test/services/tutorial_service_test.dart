import 'package:blyft/controller/services/tutorial_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('replay makes a finished feed tour show again', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await TutorialService.shouldShowHomeScreenTutorial(), isTrue);

    await TutorialService.completeHomeScreenTutorial();
    expect(await TutorialService.shouldShowHomeScreenTutorial(), isFalse);

    await TutorialService.replayHomeScreenTutorial();
    expect(await TutorialService.shouldShowHomeScreenTutorial(), isTrue);
  });
}
