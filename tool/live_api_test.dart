// Live smoke check against the real AlmanacStats API (not part of CI).
// Run: flutter test tool/live_api_test.dart
// Requests go through the app's own rate limiter (1 request/second).
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goalpulse/core/cache/cache_store.dart';
import 'package:goalpulse/core/config/app_config.dart';
import 'package:goalpulse/core/network/api_client.dart';
import 'package:goalpulse/core/network/rate_limiter.dart';
import 'package:goalpulse/data/models/match.dart';
import 'package:goalpulse/data/repository/football_repository.dart';
import 'package:goalpulse/data/sources/almanac_stats_data_source.dart';

void main() {
  final client = ApiClient(
    dio: Dio(BaseOptions(baseUrl: AppConfig.baseUrl, receiveTimeout: const Duration(seconds: 40))),
    limiter: RateLimiter(interval: AppConfig.minRequestInterval),
    memory: MemoryCacheStore(),
  );
  final source = AlmanacStatsDataSource(client);

  test('live API parses end to end', () async {
    final leagues = await source.leagues();
    expect(leagues.length, greaterThan(500));
    final live = await source.liveMatches();
    final today = await source.matches(scope: MatchScope.upcoming, date: DateTime.now());
    final finished = await source.matches(
      scope: MatchScope.finished,
      date: DateTime.now().subtract(const Duration(days: 1)),
    );
    final groups = FootballRepository.groupByLeague([...live, ...today, ...finished]);
    // ignore: avoid_print
    print(
      'leagues=${leagues.length} live=${live.length} upcoming=${today.length} '
      'finished=${finished.length} groups=${groups.length}',
    );
    for (final m in [...live.take(2), ...finished.take(3), ...today.take(1)]) {
      final d = await source.matchDetail(m.mid);
      // ignore: avoid_print
      print('match ${m.mid} ${d.match.status} events=${d.events.length} lineups=${d.hasLineups} stats=${d.hasStats}');
    }
    final table = await source.standings('laliga');
    expect(table.rows, isNotEmpty);
    final scorers = await source.topScorers(league: 'serie-a');
    expect(scorers, isNotEmpty);
    final team = await source.teamProfile('real-madrid-club-de-futbol');
    expect(team.fixtures, isNotEmpty);
    final roster = await source.teamRoster('real-madrid-club-de-futbol');
    expect(roster, isNotEmpty);
    final player = await source.playerProfile('kylian-mbappe');
    expect(player.transfers, isNotEmpty);
    final search = await FootballRepository(source).search('barcelona');
    expect(search.teams, isNotEmpty);
    expect((await source.worldCupBracket()), isNotEmpty);
    expect((await source.topTransfers(season: '2025/2026')), isNotEmpty);
    // ignore: avoid_print
    print('network requests: ${client.networkRequests}');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
