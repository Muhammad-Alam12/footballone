import '../../core/utils/text.dart';
import '../favorites/favorites_store.dart';
import '../models/common.dart';
import '../models/league.dart';
import '../models/match.dart';
import '../models/search.dart';
import '../models/team.dart';
import '../sources/football_data_source.dart';

/// Popular competitions shown first in lists, in this order.
const popularLeagueSlugs = [
  'premier-league',
  'laliga',
  'uefa-champions-league',
  'serie-a',
  'bundesliga',
  'ligue-1',
  'uefa-europa-league',
  'uefa-conference-league',
  'world-cup',
  'eredivisie',
  'liga-portugal',
  'saudi-pro-league',
  'major-league-soccer',
  'super-lig',
  'scottish-premiership',
  'fa-cup-england',
  'copa-del-rey',
  'campeonato-brasileiro-serie-a',
];

/// One league section of a match list.
class LeagueGroup {
  const LeagueGroup(this.league, this.matches);

  final LeagueRef league;
  final List<MatchSummary> matches;
}

/// Everything the Favorites tab shows.
class FavoritesFeed {
  const FavoritesFeed({this.live = const [], this.upcoming = const [], this.results = const []});

  final List<MatchSummary> live;
  final List<MatchSummary> upcoming;
  final List<MatchSummary> results;

  bool get isEmpty => live.isEmpty && upcoming.isEmpty && results.isEmpty;
}

/// App-facing data API. Screens talk to the repository; the repository
/// talks to whichever [FootballDataSource] is configured and adds the
/// app's own logic (grouping, local search, favourites feed).
class FootballRepository {
  FootballRepository(this.source);

  final FootballDataSource source;

  /// Groups matches by competition. Favourite leagues come first, then
  /// popular ones, then the rest by country and name. Live matches lead
  /// inside each group.
  static List<LeagueGroup> groupByLeague(
    List<MatchSummary> matches, {
    Set<String> favoriteLeagues = const {},
    Map<String, LeagueSummary> leagueIndex = const {},
  }) {
    final map = <String, List<MatchSummary>>{};
    final refs = <String, LeagueRef>{};
    for (final m in matches) {
      final league = m.league ?? const LeagueRef(slug: 'other', name: 'Other');
      map.putIfAbsent(league.slug, () => []).add(m);
      final known = leagueIndex[league.slug];
      refs[league.slug] ??= league.copyWith(badge: league.badge ?? known?.badge);
    }
    int rank(String slug) {
      if (favoriteLeagues.contains(slug)) return 0;
      final i = popularLeagueSlugs.indexOf(slug);
      return i >= 0 ? 1 + i : 1000;
    }

    final slugs = map.keys.toList()
      ..sort((a, b) {
        final r = rank(a).compareTo(rank(b));
        if (r != 0) return r;
        final ca = refs[a]!.country ?? 'zzz';
        final cb = refs[b]!.country ?? 'zzz';
        final c = ca.compareTo(cb);
        return c != 0 ? c : refs[a]!.displayName.compareTo(refs[b]!.displayName);
      });
    return [
      for (final slug in slugs)
        LeagueGroup(
          refs[slug]!,
          map[slug]!..sort((a, b) {
            if (a.isLive != b.isLive) return a.isLive ? -1 : 1;
            return (a.startAt ?? DateTime(2100)).compareTo(b.startAt ?? DateTime(2100));
          }),
        ),
    ];
  }

  /// Filters the cached league list locally (accent-insensitive).
  static List<LeagueSummary> filterLeagues(List<LeagueSummary> leagues, String query) {
    final q = foldText(query.trim());
    if (q.isEmpty) return leagues;
    final matches = leagues.where((l) {
      return foldText(l.displayName).contains(q) ||
          foldText(l.slug).contains(q) ||
          foldText(l.countryLabel).contains(q);
    }).toList();
    int score(LeagueSummary l) {
      final name = foldText(l.displayName);
      final pop = popularLeagueSlugs.indexOf(l.slug);
      return (name.startsWith(q) ? 0 : 100) + (pop >= 0 ? pop : 50);
    }

    matches.sort((a, b) => score(a).compareTo(score(b)));
    return matches;
  }

  /// Teams and players from the API plus leagues matched locally.
  Future<SearchResults> search(String query) async {
    final q = query.trim();
    if (q.length < 2) return const SearchResults();
    final results = await Future.wait([
      source.search(q),
      source.leagues().then((l) => filterLeagues(l, q).take(12).toList()).catchError((_) => <LeagueSummary>[]),
    ]);
    final remote = results[0] as SearchResults;
    final leagues = results[1] as List<LeagueSummary>;
    final fq = foldText(q);
    final teams = [...remote.teams]
      ..sort((a, b) {
        int s(TeamRef t) {
          final n = foldText(t.displayName);
          var score = n == fq ? 0 : (n.startsWith(fq) ? 1 : 2);
          // Push youth and women's sides below senior men's teams.
          if (RegExp(r'\b(U\d{2}|W|II|B)$').hasMatch(t.name)) score += 3;
          return score;
        }

        return s(a).compareTo(s(b));
      });
    return SearchResults(leagues: leagues, teams: teams, players: remote.players);
  }

  /// Live, next and recent matches for starred teams and leagues.
  Future<FavoritesFeed> favoritesFeed(Favorites favorites, {bool force = false}) async {
    if (favorites.isEmpty) return const FavoritesFeed();
    final teamSlugs = favorites.teamSlugs;
    final leagueSlugs = favorites.leagueSlugs;
    final byMid = <int, MatchSummary>{};
    final live = <int, MatchSummary>{};

    try {
      for (final m in await source.liveMatches(force: force)) {
        if (teamSlugs.contains(m.home.slug) ||
            teamSlugs.contains(m.away.slug) ||
            leagueSlugs.contains(m.league?.slug)) {
          live[m.mid] = m;
        }
      }
    } catch (_) {
      // Live data is optional for this view.
    }

    // Requests are queued by the rate limiter, one per second.
    for (final team in favorites.teams) {
      try {
        final profile = await source.teamProfile(team.slug, force: force);
        final ref = TeamRef(
          slug: team.slug,
          name: profile.name.isEmpty ? team.name : profile.name,
          badge: profile.badge ?? team.badge,
          flag: profile.countryFlag ?? team.flag,
          national: profile.national,
        );
        final upcoming = profile.upcoming.take(2);
        final recent = profile.results.take(2);
        for (final f in [...upcoming, ...recent]) {
          byMid.putIfAbsent(f.mid, () => f.toMatch(ref));
        }
      } catch (_) {}
    }
    for (final league in favorites.leagues) {
      try {
        final next = await source.matches(scope: MatchScope.upcoming, league: league.slug, limit: 20, force: force);
        next.sort((a, b) => (a.startAt ?? DateTime(2100)).compareTo(b.startAt ?? DateTime(2100)));
        for (final m in next.take(3)) {
          byMid.putIfAbsent(m.mid, () => m);
        }
      } catch (_) {}
    }

    for (final mid in live.keys) {
      byMid.remove(mid);
    }
    final all = byMid.values.toList();
    final upcoming = all.where((m) => m.isUpcoming || m.isLive).toList()
      ..sort((a, b) => (a.startAt ?? DateTime(2100)).compareTo(b.startAt ?? DateTime(2100)));
    final results = all.where((m) => m.isFinished).toList()
      ..sort((a, b) => (b.startAt ?? DateTime(1900)).compareTo(a.startAt ?? DateTime(1900)));
    return FavoritesFeed(live: live.values.toList(), upcoming: upcoming, results: results);
  }

  /// Squad for the team page: roster (has photos and ages), falling back to
  /// the profile's squad list.
  static Map<String, List<SquadPlayer>> groupSquad(List<SquadPlayer> players) {
    final map = <String, List<SquadPlayer>>{for (final g in positionGroups) g: []};
    final seen = <String>{};
    for (final p in players) {
      if (p.slug.isNotEmpty && !seen.add(p.slug)) continue;
      map[p.positionGroup]!.add(p);
    }
    for (final list in map.values) {
      list.sort((a, b) => (b.apps ?? 0).compareTo(a.apps ?? 0));
    }
    map.removeWhere((_, v) => v.isEmpty);
    return map;
  }
}
