// Live check of the v1.0.1 data fixes against the real API (not part of CI).
// Run: flutter test tool/verify_fixes_live_test.dart
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goalpulse/core/cache/cache_store.dart';
import 'package:goalpulse/core/config/app_config.dart';
import 'package:goalpulse/core/network/api_client.dart';
import 'package:goalpulse/core/network/rate_limiter.dart';
import 'package:goalpulse/core/utils/seasons.dart';
import 'package:goalpulse/data/models/match.dart';
import 'package:goalpulse/data/repository/football_repository.dart';
import 'package:goalpulse/data/sources/almanac_stats_data_source.dart';

void main() {
  final client = ApiClient(
    dio: Dio(BaseOptions(baseUrl: AppConfig.baseUrl, receiveTimeout: AppConfig.receiveTimeout)),
    limiter: RateLimiter(interval: AppConfig.minRequestInterval),
    memory: MemoryCacheStore(),
  );
  final src = AlmanacStatsDataSource(client);
  final repo = FootballRepository(src);

  test('fixes hold against the live API', () async {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final sw = Stopwatch()..start();
    final emissions = await repo.dayMatches(tomorrow, MatchScope.upcoming).toList();
    // ignore: avoid_print
    print(
      'tomorrow upcoming: first=${emissions.first.length} final=${emissions.last.length} '
      'emissions=${emissions.length} in ${sw.elapsed.inSeconds}s',
    );
    final counts = await src.matchCounts(tomorrow);
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    // ignore: avoid_print
    print('menu counts total=$total');
    for (final slug in ['premier-league', 'copa-del-rey', 'major-league-soccer', 'world-cup']) {
      final seasons = await src.seasons(slug);
      final current = currentSeason(seasons);
      final table = await src.standings(slug, season: current);
      final scorers = await src.topScorers(league: slug, season: current);
      final results = await src.matches(league: slug, season: current, scope: MatchScope.finished);
      // ignore: avoid_print
      print(
        '$slug current=$current table=${table.rows.length} scorers=${scorers.length} '
        'top=${scorers.isEmpty ? '-' : '${scorers.first.name} ${scorers.first.goals}'} results=${results.length}',
      );
    }
    for (final q in ['juventus', 'liverpool', 'atletico', 'haaland']) {
      final r = await repo.search(q);
      // ignore: avoid_print
      print('search $q: teams=${r.teams.take(3).map((t) => t.slug).toList()} players=${r.players.length}');
    }
    final p = await src.playerProfile('kylian-mbappe');
    // ignore: avoid_print
    print('mbappe latest form ${p.form.first.date}');
    expect(emissions.last.length, greaterThanOrEqualTo(emissions.first.length));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
