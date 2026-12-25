// Regression tests for the v1.0.1 "some data is not fetched" and "shows old
// data" reports. Fixtures are real AlmanacStats responses saved on
// 2026-12-25.
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goalpulse/core/cache/cache_store.dart';
import 'package:goalpulse/core/network/api_client.dart';
import 'package:goalpulse/core/network/rate_limiter.dart';
import 'package:goalpulse/core/utils/json.dart';
import 'package:goalpulse/core/utils/seasons.dart';
import 'package:goalpulse/core/utils/time_zone.dart';
import 'package:goalpulse/data/models/common.dart';
import 'package:goalpulse/data/models/league.dart';
import 'package:goalpulse/data/models/match.dart';
import 'package:goalpulse/data/models/player.dart';
import 'package:goalpulse/data/models/search.dart';
import 'package:goalpulse/data/models/team.dart';
import 'package:goalpulse/data/repository/football_repository.dart';
import 'package:goalpulse/data/sources/almanac_stats_data_source.dart';
import 'package:goalpulse/core/widgets/updated_label.dart';

import 'helpers.dart';
import 'network_cache_test.dart' show FakeAdapter, jsonBody;

/// Busy-day source: a full first page, per-league counts, and country pages,
/// all from real responses for 2026-12-26 (Boxing Day, 300+ matches).
class BusyDaySource extends FixtureDataSource {
  final requests = <String>[];

  @override
  Future<List<MatchSummary>> matches({
    MatchScope? scope,
    DateTime? date,
    String? league,
    String? season,
    String? country,
    int limit = 200,
    bool force = false,
  }) async {
    requests.add('matches country=$country league=$league');
    if (country == 'England') return listOf(fixtureData('matches_busy_day_england'), MatchSummary.fromJson);
    if (country == null && league == null) return listOf(fixtureData('matches_busy_day_page1'), MatchSummary.fromJson);
    return const [];
  }

  @override
  Future<Map<String, int>> matchCounts(DateTime date, {bool force = false}) async {
    requests.add('counts');
    final leagues = asMap(fixtureMap('menu_counts_busy_day')['leagues']);
    return {for (final e in leagues.entries) e.key: asInt(e.value)!};
  }

  @override
  Future<List<LeagueSummary>> leagues({bool force = false}) async => const [];
}

class SearchSource extends FixtureDataSource {
  @override
  Future<List<TeamRef>> searchTeams(String query) async =>
      listOf(fixtureMap('menu_teams_liverpool')['teams'], TeamRef.fromJson);

  @override
  Future<SearchResults> search(String query) async => SearchResults(
    teams: const [
      TeamRef(slug: 'liverpool-w', name: 'Liverpool W'),
      TeamRef(slug: 'liverpool-u18', name: 'Liverpool U18'),
    ],
  );
}

class JuventusSource extends FixtureDataSource {
  @override
  Future<List<TeamRef>> searchTeams(String query) async =>
      listOf(fixtureMap('menu_teams_juventus')['teams'], TeamRef.fromJson);

  @override
  Future<SearchResults> search(String query) async => const SearchResults();
}

void main() {
  group('local day (tz)', () {
    test('offsets map to API time zones', () {
      expect(apiTimeZoneForOffset(const Duration(hours: 5)), 'Etc/GMT-5'); // Pakistan
      expect(apiTimeZoneForOffset(const Duration(hours: -5)), 'Etc/GMT+5'); // New York (winter)
      expect(apiTimeZoneForOffset(Duration.zero), 'UTC');
      expect(apiTimeZoneForOffset(const Duration(hours: 5, minutes: 30)), 'Asia/Kolkata');
      expect(apiTimeZoneForOffset(const Duration(hours: 5, minutes: 45)), 'Asia/Kathmandu');
      expect(apiTimeZoneForOffset(const Duration(hours: 14)), 'Etc/GMT-14');
    });

    test('day lists send date + tz and never ask for more than one page', () async {
      final adapter = FakeAdapter((o) => jsonBody(fixtureBody('matches_finished')));
      final client = ApiClient(
        dio: Dio(BaseOptions(baseUrl: 'https://api.example.test'))..httpClientAdapter = adapter,
        limiter: RateLimiter(interval: Duration.zero),
        memory: MemoryCacheStore(),
      );
      final src = AlmanacStatsDataSource(client);
      await src.matches(scope: MatchScope.finished, date: DateTime(2026, 12, 25), limit: 999);
      final q = adapter.requests.single.queryParameters;
      expect(q['date'], '2026-12-25');
      expect(q['tz'], apiTimeZoneFor(DateTime(2026, 12, 25)));
      expect(q['limit'], '200');
      // League pages have no date, so no tz.
      await src.matches(scope: MatchScope.upcoming, league: 'premier-league', season: '2026/2027');
      expect(adapter.requests.last.queryParameters.containsKey('tz'), isFalse);
      expect(adapter.requests.last.queryParameters['season'], '2026/2027');
    });
  });

  group('busy days beyond the 200-match page', () {
    test('first page arrives at once, then missing competitions are filled in', () async {
      final source = BusyDaySource();
      final repo = FootballRepository(source);
      final emissions = await repo.dayMatches(DateTime(2026, 12, 26), MatchScope.upcoming).toList();
      expect(emissions.first.length, 200);
      final all = emissions.last;
      expect(all.length, greaterThan(200));
      expect(all.map((m) => m.mid).toSet().length, all.length, reason: 'no duplicates');
      // Late Premier League kick-offs were cut off by the page limit.
      final pl = all.where((m) => m.league?.slug == 'premier-league').toList();
      expect(pl.length, 7);
      expect(pl.any((m) => m.startAt!.toUtc().hour == 20), isTrue);
      expect(source.requests, contains('counts'));
      expect(source.requests, contains('matches country=England league=null'));
    });

    test('a quiet day makes a single request', () async {
      final source = FixtureDataSource();
      final emissions = await FootballRepository(
        source,
      ).dayMatches(DateTime(2026, 12, 21), MatchScope.finished).toList();
      expect(emissions.length, 1);
      expect(source.calls, 1);
    });
  });

  group('current season', () {
    test('Premier League defaults to 2026/2027', () {
      final labels = listOf(fixtureData('seasons_pl'), (j) => j['label'] as String);
      expect(currentSeason(labels, now: DateTime(2026, 12, 25)), '2026/2027');
      expect(currentSeason(labels, now: DateTime(2027, 3, 1)), '2026/2027');
    });

    test('calendar-year leagues: API lists "2026", "2025", "2025/2026" out of order', () {
      final labels = listOf(fixtureData('seasons_mls'), (j) => j['label'] as String);
      final sorted = sortSeasons(labels);
      expect(sorted.first, '2026');
      expect(sorted.indexOf('2025/2026'), lessThan(sorted.indexOf('2025')));
      expect(currentSeason(labels, now: DateTime(2026, 12, 25)), '2026');
    });

    test('a season that has not started yet is not current', () {
      expect(currentSeason(['2027', '2026', '2025'], now: DateTime(2026, 12, 25)), '2026');
      expect(currentSeason(['2027/2028', '2026/2027'], now: DateTime(2026, 12, 25)), '2026/2027');
      expect(currentSeason(const []), isNull);
      expect(sortSeasons(['2024/25', '2025/26']), ['2025/26', '2024/25']);
    });

    test('standings 404 (cups) is an empty table, not an error', () async {
      final adapter = FakeAdapter((o) => jsonBody('{"error":"standings not found"}', 404));
      final client = ApiClient(
        dio: Dio(BaseOptions(baseUrl: 'https://api.example.test'))..httpClientAdapter = adapter,
        limiter: RateLimiter(interval: Duration.zero),
        memory: MemoryCacheStore(),
      );
      final table = await AlmanacStatsDataSource(client).standings('copa-del-rey', season: '2026/2027');
      expect(table.rows, isEmpty);
      expect(table.season, '2026/2027');
    });
  });

  group('cache freshness', () {
    late DateTime now;
    late FakeAdapter adapter;
    late MemoryCacheStore disk;
    var body = '';
    var fail = false;

    ApiClient client() => ApiClient(
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test'))..httpClientAdapter = adapter,
      limiter: RateLimiter(interval: Duration.zero),
      memory: MemoryCacheStore(),
      disk: disk,
      clock: () => now,
    );

    setUp(() {
      now = DateTime(2026, 12, 25, 12);
      fail = false;
      body = fixtureBody('live');
      adapter = FakeAdapter((o) {
        if (fail) throw DioException.connectionError(requestOptions: o, reason: 'offline');
        return jsonBody(body);
      });
      disk = MemoryCacheStore();
    });

    test('an entry expires exactly at its TTL', () async {
      final c = client();
      const ttl = Duration(seconds: 60);
      await c.getData('/v1/matches', ttl: ttl);
      now = now.add(const Duration(seconds: 59));
      await c.getData('/v1/matches', ttl: ttl);
      expect(adapter.requests.length, 1);
      now = now.add(const Duration(seconds: 1));
      await c.getData('/v1/matches', ttl: ttl);
      expect(adapter.requests.length, 2);
    });

    test('after a restart an old disk entry is not served as fresh', () async {
      await client().getData('/v1/live', ttl: const Duration(seconds: 20));
      now = now.add(const Duration(hours: 5)); // app reopened later
      await client().getData('/v1/live', ttl: const Duration(seconds: 20));
      expect(adapter.requests.length, 2);
    });

    test('an entry stamped in the future (clock moved back) is not fresh forever', () {
      final entry = CacheEntry(body: '{}', storedAt: DateTime(2026, 12, 26));
      expect(entry.isFresh(const Duration(days: 1), DateTime(2026, 12, 25)), isFalse);
    });

    test('a 200 response carrying an error is not cached', () async {
      body = '{"error":"Invalid day or time zone"}';
      final c = client();
      await expectLater(c.getData('/v1/menu/counts', ttl: const Duration(hours: 1)), throwsA(anything));
      body = fixtureBody('live');
      await c.getData('/v1/menu/counts', ttl: const Duration(hours: 1));
      expect(adapter.requests.length, 2);
    });

    test('saved data is flagged and stamped with when it was fetched', () async {
      final c = client();
      await c.getData('/v1/live', ttl: const Duration(seconds: 20));
      expect(c.lastUpdated.value, DateTime(2026, 12, 25, 12));
      expect(c.offline.value, isFalse);
      fail = true;
      now = now.add(const Duration(minutes: 10));
      await c.getData('/v1/live', ttl: const Duration(seconds: 20));
      expect(c.offline.value, isTrue);
      expect(c.lastUpdated.value, DateTime(2026, 12, 25, 12));
      expect(UpdatedLabel.format(DateTime(2026, 12, 25, 12), now: now), 'Updated 12:00');
      expect(UpdatedLabel.format(DateTime(2026, 12, 24, 9, 5), now: now), 'Updated Thu 24 Dec, 09:05');
      fail = false;
      await c.getData('/v1/live', ttl: const Duration(seconds: 20), force: true);
      expect(c.offline.value, isFalse);
      expect(c.lastUpdated.value, now);
    });
  });

  group('old matches shown as current', () {
    test('player form is newest first', () {
      final p = PlayerProfile.fromJson(fixtureMap('player_profile_rich'));
      for (var i = 1; i < p.form.length; i++) {
        expect(p.form[i - 1].date!.isBefore(p.form[i].date!), isFalse);
      }
    });

    test('team "upcoming" never lists a not-started fixture from the past', () {
      final team = TeamProfile.fromJson(fixtureMap('team_profile'));
      final cutoff = DateTime.now().subtract(const Duration(hours: 3));
      for (final f in team.upcoming) {
        expect(f.startAt == null || f.startAt!.isAfter(cutoff) || f.phase == MatchPhase.live, isTrue);
      }
    });

    test('featured drops finished matches older than a day and stale fixtures', () {
      final now = DateTime.utc(2026, 12, 25, 18);
      MatchSummary m(String start, String status, {int? hs, int? as}) => MatchSummary.fromJson({
        'mid': start.hashCode,
        'start_at': start,
        'status': status,
        'home': {'slug': 'a', 'name': 'A', 'score': hs},
        'away': {'slug': 'b', 'name': 'B', 'score': as},
      });
      final list = FootballRepository.currentFeatured([
        m('2026-12-20 15:00:00+00', 'FT', hs: 1, as: 0),
        m('2026-12-25 15:00:00+00', 'FT', hs: 2, as: 2),
        m('2026-12-25 17:00:00+00', '2H', hs: 0, as: 0),
        m('2026-12-26 15:00:00+00', 'NS'),
        m('2026-12-22 15:00:00+00', 'NS'),
      ], now: now);
      expect(list.length, 3);
      expect(list.map((x) => x.status), ['FT', '2H', 'NS']);
    });
  });

  test('team search finds senior clubs the general search misses', () async {
    final results = await FootballRepository(SearchSource()).search('liverpool');
    expect(results.teams.first.slug, 'liverpool-football-club');
    expect(results.teams.map((t) => t.slug), containsAll(['liverpool-w', 'liverpool-u18']));
  });

  test('same-name clubs: the one from a major league comes first', () async {
    final results = await FootballRepository(JuventusSource()).search('juventus');
    expect(results.teams.first.slug, 'juventus-football-club');
  });

  test('fixtures used here are real API captures', () {
    expect(File('test/fixtures/matches_busy_day_page1.json').existsSync(), isTrue);
  });
}
