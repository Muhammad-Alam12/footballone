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

  /// Matches of one local day and scope, as a stream: the first page at once,
  /// then (only on busy days) the rest.
  ///
  /// `/v1/matches` returns at most 200 matches and has no offset, ordered by
  /// kick-off, so on a busy day (Boxing Day has 300+) every evening kick-off
  /// was simply missing. When the first page is full, the per-competition
  /// counts for that day show which competitions are incomplete, and those
  /// are fetched by country (one request covers all of a country's
  /// competitions) or by competition when the country is unknown or itself
  /// overflows a page.
  Stream<List<MatchSummary>> dayMatches(DateTime date, MatchScope scope, {bool force = false}) async* {
    const page = 200;
    final first = await source.matches(scope: scope, date: date, limit: page, force: force);
    final byMid = <int, MatchSummary>{for (final m in first) m.mid: m};
    yield first;
    if (first.length < page) return;

    Map<String, int> counts;
    try {
      counts = await source.matchCounts(date, force: force);
    } catch (_) {
      return; // keep the first page
    }
    Map<String, int> have() {
      final c = <String, int>{};
      for (final m in byMid.values) {
        final slug = m.league?.slug;
        if (slug != null) c[slug] = (c[slug] ?? 0) + 1;
      }
      return c;
    }

    final got = have();
    final missing = counts.entries.where((e) => (got[e.key] ?? 0) < e.value).map((e) => e.key).toList();
    if (missing.isEmpty) return;

    final countryOf = <String, String?>{};
    for (final m in first) {
      if (m.league != null) countryOf[m.league!.slug] = m.league!.country;
    }
    try {
      for (final l in await source.leagues()) {
        countryOf.putIfAbsent(l.slug, () => l.country);
      }
    } catch (_) {}

    final byCountry = <String, List<String>>{};
    final single = <String>[];
    for (final slug in missing) {
      final c = countryOf[slug];
      c == null ? single.add(slug) : byCountry.putIfAbsent(c, () => []).add(slug);
    }
    for (final e in byCountry.entries) {
      if (e.value.length == 1) {
        single.add(e.value.single);
        continue;
      }
      try {
        final list = await source.matches(scope: scope, date: date, country: e.key, limit: page, force: force);
        for (final m in list) {
          byMid[m.mid] = m;
        }
        if (list.length >= page) single.addAll(e.value); // that country overflowed too
        yield byMid.values.toList();
      } catch (_) {
        single.addAll(e.value);
      }
    }
    for (final slug in single) {
      final known = have()[slug] ?? 0;
      if (known >= (counts[slug] ?? 0)) continue;
      try {
        final list = await source.matches(scope: scope, date: date, league: slug, limit: page, force: force);
        for (final m in list) {
          byMid[m.mid] = m;
        }
        yield byMid.values.toList();
      } catch (_) {}
    }
  }

  /// Featured carousel: only matches that are live, still to come, or
  /// finished within the last day, never old fixtures presented as current.
  static List<MatchSummary> currentFeatured(List<MatchSummary> list, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final cutoff = n.subtract(const Duration(hours: 24));
    return list.where((m) {
      if (m.isLive) return true;
      final start = m.startAt;
      if (start == null) return false;
      if (m.isUpcoming) return !m.isStaleUpcoming(now: n);
      return start.isAfter(cutoff);
    }).toList()..sort((a, b) => (a.startAt ?? DateTime(2100)).compareTo(b.startAt ?? DateTime(2100)));
  }

  /// Teams and players from the API plus leagues matched locally.
  ///
  /// Teams come from two endpoints: `/v1/menu/teams` (relevance-ranked, finds
  /// senior clubs such as Juventus or Liverpool FC) and `/v1/wc/search`
  /// (also answers players, but caps teams at 10 and often fills them with
  /// youth and women's sides). Either may fail without emptying the screen.
  Future<SearchResults> search(String query) async {
    final q = query.trim();
    if (q.length < 2) return const SearchResults();
    Object? firstError;
    Future<T> soft<T>(Future<T> f, T fallback) => f.catchError((Object e) {
      firstError ??= e;
      return fallback;
    });
    final results = await Future.wait([
      soft<SearchResults>(source.search(q), const SearchResults()),
      soft<List<TeamRef>>(source.searchTeams(q), const <TeamRef>[]),
      source.leagues().then((l) => filterLeagues(l, q).take(12).toList()).catchError((_) => <LeagueSummary>[]),
    ]);
    final remote = results[0] as SearchResults;
    final menuTeams = results[1] as List<TeamRef>;
    final leagues = results[2] as List<LeagueSummary>;
    if (remote.isEmpty && menuTeams.isEmpty && firstError != null && leagues.isEmpty) {
      throw firstError!;
    }
    final seen = <String>{};
    final merged = [...menuTeams, ...remote.teams].where((t) => t.slug.isNotEmpty && seen.add(t.slug)).toList();
    final fq = foldText(q);
    final order = {for (var i = 0; i < merged.length; i++) merged[i].slug: i};
    int score(TeamRef t) {
      final n = foldText(t.displayName);
      var s = n == fq ? 0 : (n.startsWith(fq) ? 1 : 2);
      // Push youth and women's sides below senior teams.
      if (RegExp(r'\b(U\d{2}|W|II|III|B)$').hasMatch(t.name.trim())) s += 3;
      return s;
    }

    // Same-name clubs ("Juventus" in Italy, Brazil and Haiti): clubs from
    // the popular leagues first, national teams next, then API order.
    int league(TeamRef t) {
      final i = popularLeagueSlugs.indexOf(t.leagueSlug ?? '');
      if (i >= 0) return i;
      return t.national ? 100 : 200;
    }

    final teams = merged
      ..sort((a, b) {
        var c = score(a).compareTo(score(b));
        if (c != 0) return c;
        c = league(a).compareTo(league(b));
        return c != 0 ? c : order[a.slug]!.compareTo(order[b.slug]!);
      });
    return SearchResults(leagues: leagues, teams: teams.take(25).toList(), players: remote.players);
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
    final upcoming = all.where((m) => (m.isUpcoming && !m.isStaleUpcoming()) || m.isLive).toList()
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
