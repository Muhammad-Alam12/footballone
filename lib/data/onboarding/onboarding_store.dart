import 'package:shared_preferences/shared_preferences.dart';

/// Remembers whether the first-launch onboarding was finished (or skipped).
class OnboardingStore {
  OnboardingStore(this._prefs);

  static const key = 'onboarding.completed.v1';

  final SharedPreferences _prefs;

  bool get completed => _prefs.getBool(key) ?? false;

  Future<void> complete() => _prefs.setBool(key, true);

  /// For Settings: show the introduction again on next launch.
  Future<void> reset() => _prefs.remove(key);
}

/// Where the app goes after the splash.
String routeAfterSplash({required bool onboardingCompleted}) => onboardingCompleted ? '/matches' : '/onboarding';
