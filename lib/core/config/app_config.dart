/// Central configuration for GoalPulse.
///
/// To point the app at a different backend (for example API-Football),
/// change [baseUrl] and provide a new `FootballDataSource` implementation
/// (see `lib/data/sources/football_data_source.dart` and the README).
class AppConfig {
  AppConfig._();

  static const String appName = 'GoalPulse';
  static const String appVersion = '1.0.1';

  /// Base URL of the AlmanacStats public API (no key required).
  static const String baseUrl = 'https://api.almanacstats.com';

  /// Attribution required by the AlmanacStats terms of use.
  static const String attributionLabel = 'Data: almanacstats.com';
  static const String attributionUrl = 'https://almanacstats.com';

  /// AlmanacStats asks clients to stay at roughly one request per second.
  static const Duration minRequestInterval = Duration(milliseconds: 1000);

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 30);

  /// How often live screens poll while visible.
  static const Duration liveRefreshInterval = Duration(seconds: 30);
}

/// Cache time-to-live policy, one value per kind of data.
class CacheTtl {
  CacheTtl._();

  /// Shorter than [AppConfig.liveRefreshInterval] so every auto-refresh tick
  /// reaches the server instead of re-reading the previous answer.
  static const Duration live = Duration(seconds: 20);

  /// Today's lists (kick-offs move from Upcoming to Live to Finished).
  static const Duration today = Duration(seconds: 60);
  static const Duration fixtures = Duration(minutes: 5);

  /// Player pages carry recent form and season numbers.
  static const Duration playerProfile = Duration(hours: 2);
  static const Duration standings = Duration(minutes: 30);
  static const Duration profiles = Duration(hours: 24);

  /// Finished matches older than a couple of days never change.
  static const Duration archive = Duration(hours: 24);
}
