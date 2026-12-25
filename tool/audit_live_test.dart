// Full live audit of every screen's data path against the real AlmanacStats
// API (not part of CI). Run: flutter test tool/audit_live_test.dart
// Writes a JSON report to build/audit_report.json. Requests are paced by the
// app's own rate limiter (1 request/second).
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goalpulse/core/cache/cache_store.dart';
import 'package:goalpulse/core/config/app_config.dart';
import 'package:goalpulse/core/network/api_client.dart';
import 'package:goalpulse/core/network/rate_limiter.dart';
import 'package:goalpulse/data/models/match.dart';
import 'package:goalpulse/data/repository/football_repository.dart';
import 'package:goalpulse/data/sources/almanac_stats_data_source.dart';

final _log = <Map<String, dynamic>>[];

Future<T?> check<T>(String name, Future<T> Function() call, [List<String> Function(T v)? validate]) async {
  final sw = Stopwatch()..start();
  try {
    final v = await call();
    final problems = validate == null ? const <String>[] : validate(v);
    _log.add({'name': name, 'ok': problems.isEmpty, 'ms': sw.elapsedMilliseconds, 'problems': problems});
    // ignore: avoid_print
    print('${problems.isEmpty ? 'OK  ' : 'WARN'} $name ${problems.join('; ')}');
    return v;
  } catch (e, st) {
    _log.add({
      'name': name,
      'ok': false,
      'ms': sw.elapsedMilliseconds,
      'error': '${e.runtimeType}: $e',
      'stack': '$st'.split('\n').take(4).join(' | '),
    });
    // ignore: avoid_print
    print('ERR  $name ${e.runtimeType}: $e');
    return null;
  }
}

List<String> nonEmpty(Iterable<Object?> v, String what) => v.isEmpty ? ['$what empty'] : const [];

void main() {
  final client = ApiClient(
    dio: Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
      ),
    ),
    limiter: RateLimiter(interval: AppConfig.minRequestInterval),
    memory: MemoryCacheStore(),
  );
  final src = AlmanacStatsDataSource(client);
  final repo = FootballRepository(src);

  test('live audit', () async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final mids = <String, int>{};
    final teamSlugs = <String>{};
    final leagueSlugs = <String>{};
    final playerSlugs = <String>{};

    // Matches screen.
    for (final d in [-1, 0, 1]) {
      final date = today.add(Duration(days: d));
      for (final scope in MatchScope.values) {
        final list = await check('matches d=$d ${scope.name}', () => src.matches(scope: scope, date: date), (v) {
          final p = <String>[];
          if (v.length >= 200) p.add('SATURATED at ${v.length} (limit cap): later matches missing');
          final wrongDay = v
              .where((m) => m.startAt != null && DateTime(m.startAt!.year, m.startAt!.month, m.startAt!.day) != date)
              .length;
          if (wrongDay > 0) p.add('$wrongDay matches not on local day');
          if (v.any((m) => m.mid == 0)) p.add('mid=0 present');
          if (v.any((m) => m.home.slug.isEmpty || m.away.slug.isEmpty)) p.add('empty team slug');
          return p;
        });
        for (final m in list ?? const <MatchSummary>[]) {
          mids.putIfAbsent('${scope.name}-${m.league?.slug}', () => m.mid);
          teamSlugs.add(m.home.slug);
          if (m.league != null) leagueSlugs.add(m.league!.slug);
        }
      }
    }
    final live = await check('live', () => src.liveMatches());
    for (final m in live ?? const <MatchSummary>[]) {
      mids['live-${m.league?.slug}'] = m.mid;
    }
    await check('featured', () => src.featuredMatches(), (v) => nonEmpty(v, 'featured'));

    // Match detail: PL 501967 plus a spread of others.
    final pick = <int>{501967, ...mids.values.take(10)};
    for (final mid in pick) {
      final d = await check('match $mid', () => src.matchDetail(mid), (v) {
        final p = <String>[];
        if (v.match.home.slug.isEmpty) p.add('no home slug');
        for (final l in [v.lineupHome, v.lineupAway]) {
          if (l != null && l.starters.isNotEmpty && !l.hasGrid) p.add('lineup without full grid (${l.formation})');
        }
        return p;
      });
      if (d != null) {
        for (final p in [...d.playersHome, ...d.playersAway].take(4)) {
          if (p.slug.isNotEmpty) playerSlugs.add(p.slug);
        }
        if (d.match.league != null) leagueSlugs.add(d.match.league!.slug);
      }
    }

    // Leagues.
    final leagues = await check(
      'leagues',
      () => src.leagues(),
      (v) => v.length < 500 ? ['only ${v.length}'] : const [],
    );
    final leagueSet = {for (final l in leagues ?? const []) l.slug};
    final missingFromIndex = leagueSlugs.where((s) => !leagueSet.contains(s)).toList();
    _log.add({
      'name': 'match league slugs missing from /v1/leagues',
      'ok': missingFromIndex.isEmpty,
      'problems': missingFromIndex,
    });
    for (final slug in [
      'premier-league',
      'laliga',
      'uefa-champions-league',
      'fa-cup-england',
      'copa-del-rey',
      'premier-liga-ukraine',
      'world-cup',
      ...leagueSlugs.take(6),
    ]) {
      await check('league $slug info', () => src.league(slug));
      final seasons = await check('league $slug seasons', () => src.seasons(slug), (v) => nonEmpty(v, 'seasons'));
      final table = await check(
        'league $slug standings',
        () => src.standings(slug),
        (v) => nonEmpty(v.rows, 'standings'),
      );
      for (final r in (table?.rows ?? const []).take(2)) {
        teamSlugs.add(r.team.slug);
      }
      if (seasons != null && seasons.length > 1) {
        await check(
          'league $slug standings ${seasons[1]}',
          () => src.standings(slug, season: seasons[1]),
          (v) => nonEmpty(v.rows, 'old standings'),
        );
        await check(
          'league $slug results ${seasons[1]}',
          () => src.matches(league: slug, season: seasons[1], scope: MatchScope.finished),
          (v) => nonEmpty(v, 'old results'),
        );
      }
      await check('league $slug fixtures', () => src.matches(league: slug, scope: MatchScope.upcoming));
      await check(
        'league $slug results',
        () => src.matches(league: slug, scope: MatchScope.finished),
        (v) => nonEmpty(v, 'results'),
      );
      final sc = await check('league $slug scorers', () => src.topScorers(league: slug), (v) => nonEmpty(v, 'scorers'));
      for (final s in (sc ?? const []).take(1)) {
        playerSlugs.add(s.slug);
      }
    }
    await check('global scorers', () => src.topScorers(), (v) => nonEmpty(v, 'scorers'));

    // Teams.
    for (final slug in [
      'real-madrid-club-de-futbol',
      'arsenal-football-club',
      'argentina',
      'brazil',
      ...teamSlugs.take(6),
    ]) {
      final prof = await check(
        'team $slug profile',
        () => src.teamProfile(slug),
        (v) => nonEmpty(v.fixtures, 'fixtures'),
      );
      await check('team $slug info', () => src.team(slug));
      final roster = await check('team $slug roster', () => src.teamRoster(slug), (v) => nonEmpty(v, 'roster'));
      for (final p in (roster ?? const []).take(1)) {
        playerSlugs.add(p.slug);
      }
      if (prof?.club?.league != null) leagueSlugs.add(prof!.club!.league!.slug);
    }

    // Transfers / valuable.
    final tt = await check('top transfers all', () => src.topTransfers(), (v) => nonEmpty(v, 'transfers'));
    final seasons = await check('transfer seasons', () => src.transferSeasons(), (v) => nonEmpty(v, 'seasons'));
    if (seasons != null && seasons.isNotEmpty) {
      for (final s in seasons.take(2)) {
        await check(
          'top transfers ${s.label}',
          () => src.topTransfers(season: s.label),
          (v) => nonEmpty(v, 'season transfers'),
        );
      }
    }
    for (final t in (tt ?? const []).take(2)) {
      playerSlugs.add(t.playerSlug);
      if (t.toSlug != null) {
        await check('transfer to-team ${t.toSlug}', () => src.teamProfile(t.toSlug!));
      }
    }
    final mv = await check('most valuable', () => src.mostValuablePlayers(), (v) => nonEmpty(v, 'players'));
    for (final p in (mv ?? const []).take(1)) {
      playerSlugs.add(p.slug);
    }

    // Players.
    for (final slug in {
      'kylian-mbappe',
      'lionel-messi',
      'erling-haaland',
      'lamine-yamal',
      'zinedine-zidane',
      ...playerSlugs.take(8),
    }) {
      await check('player $slug profile', () => src.playerProfile(slug));
      await check('player $slug info', () => src.player(slug));
    }

    // Search.
    for (final q in ['barcelona', 'messi', 'haaland', 'arsenal', 'premier', 'salah', 'pakistan']) {
      await check('search $q', () => repo.search(q), (v) => v.isEmpty ? ['no results'] : const []);
    }

    // World Cup.
    await check('wc overview', () => src.worldCupOverview());
    await check('wc groups', () => src.worldCupGroups(), (v) => nonEmpty(v, 'groups'));
    await check('wc bracket', () => src.worldCupBracket(), (v) => nonEmpty(v, 'bracket'));
    await check('wc leaders', () => src.worldCupLeaders(), (v) => nonEmpty(v.scorers, 'scorers'));
    await check('wc venues', () => src.worldCupVenues(), (v) => nonEmpty(v, 'venues'));

    File('build/audit_report.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(_log));
    // ignore: avoid_print
    print('requests=${client.networkRequests} failures=${_log.where((e) => e['ok'] == false).length}');
  }, timeout: const Timeout(Duration(minutes: 15)));
}
