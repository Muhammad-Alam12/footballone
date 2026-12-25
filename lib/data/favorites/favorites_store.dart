import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/common.dart';

/// A starred competition, stored with enough data to render offline.
class FavoriteLeague {
  const FavoriteLeague({required this.slug, required this.name, this.country, this.badge, this.flag});

  final String slug;
  final String name;
  final String? country;
  final String? badge;
  final String? flag;

  LeagueRef toRef() => LeagueRef(slug: slug, name: name, country: country, badge: badge, flag: flag);

  Map<String, dynamic> toJson() => {'slug': slug, 'name': name, 'country': country, 'badge': badge, 'flag': flag};

  factory FavoriteLeague.fromJson(Map<String, dynamic> j) => FavoriteLeague(
    slug: j['slug'] as String,
    name: j['name'] as String? ?? j['slug'] as String,
    country: j['country'] as String?,
    badge: j['badge'] as String?,
    flag: j['flag'] as String?,
  );
}

class Favorites {
  const Favorites({this.teams = const [], this.leagues = const []});

  final List<TeamRef> teams;
  final List<FavoriteLeague> leagues;

  bool get isEmpty => teams.isEmpty && leagues.isEmpty;
  bool hasTeam(String slug) => teams.any((t) => t.slug == slug);
  bool hasLeague(String slug) => leagues.any((l) => l.slug == slug);
  Set<String> get teamSlugs => teams.map((t) => t.slug).toSet();
  Set<String> get leagueSlugs => leagues.map((l) => l.slug).toSet();
}

/// Persists favourites in SharedPreferences as JSON.
class FavoritesStore {
  FavoritesStore(this._prefs);

  final SharedPreferences _prefs;
  static const _teamsKey = 'favorites.teams.v1';
  static const _leaguesKey = 'favorites.leagues.v1';

  Favorites load() {
    List<Map<String, dynamic>> read(String key) {
      final raw = _prefs.getString(key);
      if (raw == null) return const [];
      try {
        return (jsonDecode(raw) as List).whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();
      } catch (_) {
        return const [];
      }
    }

    return Favorites(
      teams: read(_teamsKey).map(TeamRef.fromJson).where((t) => t.slug.isNotEmpty).toList(),
      leagues: read(_leaguesKey).map(FavoriteLeague.fromJson).toList(),
    );
  }

  Future<void> save(Favorites favorites) async {
    await _prefs.setString(_teamsKey, jsonEncode(favorites.teams.map((t) => t.toJson()).toList()));
    await _prefs.setString(_leaguesKey, jsonEncode(favorites.leagues.map((l) => l.toJson()).toList()));
  }
}
