import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/favorites/favorites_store.dart';
import '../../data/models/common.dart';
import '../../data/models/league.dart';
import '../../data/repository/football_repository.dart';
import '../../data/sources/almanac_stats_data_source.dart';
import '../../data/sources/football_data_source.dart';
import '../cache/cache_store.dart';
import '../config/app_config.dart';
import '../network/api_client.dart';
import '../network/rate_limiter.dart';

/// Overridden in `main()` with the loaded instance.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider must be overridden'),
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.baseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      headers: {'Accept': 'application/json', 'User-Agent': 'GoalPulse/${AppConfig.appVersion} (Flutter)'},
    ),
  );
  return ApiClient(
    dio: dio,
    limiter: RateLimiter(interval: AppConfig.minRequestInterval),
    memory: MemoryCacheStore(),
    disk: DiskCacheStore(() async {
      final base = await getApplicationCacheDirectory();
      return Directory('${base.path}/goalpulse_http');
    }),
  );
});

/// Swap this provider to change the backend (see README).
final footballDataSourceProvider = Provider<FootballDataSource>(
  (ref) => AlmanacStatsDataSource(ref.watch(apiClientProvider)),
);

final repositoryProvider = Provider<FootballRepository>(
  (ref) => FootballRepository(ref.watch(footballDataSourceProvider)),
);

/// True while cached data is shown because the network is unreachable.
final offlineProvider = Provider<ValueNotifier<bool>>((ref) => ref.watch(apiClientProvider).offline);

// ---------------------------------------------------------------- theme

class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'settings.themeMode';

  @override
  ThemeMode build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_key);
    return ThemeMode.values.firstWhere((m) => m.name == saved, orElse: () => ThemeMode.dark);
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(sharedPreferencesProvider).setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

// ------------------------------------------------------------ favourites

class FavoritesController extends Notifier<Favorites> {
  late FavoritesStore _store;

  @override
  Favorites build() {
    _store = FavoritesStore(ref.watch(sharedPreferencesProvider));
    return _store.load();
  }

  Future<void> toggleTeam(TeamRef team) async {
    final teams = [...state.teams];
    final i = teams.indexWhere((t) => t.slug == team.slug);
    if (i >= 0) {
      teams.removeAt(i);
    } else {
      teams.add(team);
    }
    state = Favorites(teams: teams, leagues: state.leagues);
    await _store.save(state);
  }

  Future<void> toggleLeague(LeagueRef league) async {
    final leagues = [...state.leagues];
    final i = leagues.indexWhere((l) => l.slug == league.slug);
    if (i >= 0) {
      leagues.removeAt(i);
    } else {
      leagues.add(
        FavoriteLeague(
          slug: league.slug,
          name: league.displayName,
          country: league.country,
          badge: league.badge,
          flag: league.flag,
        ),
      );
    }
    state = Favorites(teams: state.teams, leagues: leagues);
    await _store.save(state);
  }
}

final favoritesProvider = NotifierProvider<FavoritesController, Favorites>(FavoritesController.new);

// ------------------------------------------------------- shared lookups

/// All competitions (cached for a day); also used for badges and search.
final leaguesProvider = FutureProvider<List<LeagueSummary>>((ref) => ref.watch(footballDataSourceProvider).leagues());

/// slug -> league, for badges in match lists. Empty until loaded.
final leagueIndexProvider = Provider<Map<String, LeagueSummary>>((ref) {
  final leagues = ref.watch(leaguesProvider).valueOrNull ?? const [];
  return {for (final l in leagues) l.slug: l};
});
