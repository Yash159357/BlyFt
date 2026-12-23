import 'package:shared_preferences/shared_preferences.dart';

class TutorialService {
  static const String _tutorialKey = 'tutorialShown';
  static const String _homeScreenTutorialKey = 'homeScreenTutorialShown';

  static Future<bool> shouldShowTutorial() async {
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool(_tutorialKey) ?? false);
    // return true;
  }

  static Future<void> completeTutorial() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_tutorialKey, true);
  }

  // Home screen specific tutorial methods
  static Future<bool> shouldShowHomeScreenTutorial() async {
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool(_homeScreenTutorialKey) ?? false);
    // return true;
  }

  static Future<void> completeHomeScreenTutorial() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_homeScreenTutorialKey, true);
  }

  /// Makes the feed tour show again the next time the feed opens.
  static Future<void> replayHomeScreenTutorial() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_homeScreenTutorialKey);
  }

  // Reset tutorial for testing purposes
  static Future<void> resetTutorials() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tutorialKey);
    await prefs.remove(_homeScreenTutorialKey);
  }
}

