import 'package:flutter_test/flutter_test.dart';
import 'package:goalpulse/core/utils/formatters.dart';
import 'package:goalpulse/core/utils/json.dart';
import 'package:goalpulse/data/models/league.dart';
import 'package:goalpulse/data/models/match.dart';
import 'package:goalpulse/data/models/match_detail.dart';
import 'package:goalpulse/data/models/player.dart';
import 'package:goalpulse/data/models/search.dart';
import 'package:goalpulse/data/models/team.dart';
import 'package:goalpulse/data/models/transfer.dart';
import 'package:goalpulse/data/models/world_cup.dart';

import 'helpers.dart';

void main() {
  group('match lists', () {
    test('parses /v1/live', () {
      final live = listOf(fixtureData('live'), MatchSummary.fromJson);
      expect(live, isNotEmpty);
      final m = live.first;
      expect(m.mid, greaterThan(0));
      expect(m.isLive, isTrue);
      expect(m.home.name, isNotEmpty);
      expect(m.league?.slug, isNotEmpty);
      expect(m.startAt, isNotNull);
      expect(m.liveLabel, anyOf(endsWith("'"), equals('HT'), equals('Live')));
    });

    test('parses finished matches with scores and UTC kick-off', () {
      final list = listOf(fixtureData('matches_finished'), MatchSummary.fromJson);
      expect(list.length, 20);
      expect(list.every((m) => m.isFinished), isTrue);
      expect(list.every((m) => m.hasScore), isTrue);
      expect(list.first.startAt!.toUtc().year, 2026);
    });

    test('featured carries venue and league badge', () {
      final f = listOf(fixtureData('featured'), MatchSummary.fromJson).first;
      expect(f.venue?.name, 'Tottenham Hotspur Stadium');
      expect(f.league?.badge, contains('/league/badge/'));
      expect(f.league?.displayName, 'Premier League');
      expect(f.isUpcoming, isTrue);
    });

    test('status phases', () {
      expect(phaseFor('NS'), MatchPhase.upcoming);
      expect(phaseFor('2H'), MatchPhase.live);
      expect(phaseFor('HT'), MatchPhase.live);
      expect(phaseFor('PEN'), MatchPhase.finished);
      expect(phaseFor('PST'), MatchPhase.postponed);
      expect(phaseFor('???'), MatchPhase.unknown);
    });
  });

  group('match detail', () {
    final full = MatchDetail.fromJson(fixtureMap('match_detail_full'));

    test('header fields', () {
      expect(full.match.mid, 492125);
      expect(full.match.home.score, 3);
      expect(full.match.away.score, 2);
      expect(full.match.home.context?.position, 13);
      expect(full.referee, 'Andrew Madley');
      expect(full.halfTime.toString(), '1–0');
      expect(full.match.venue?.name, 'City Ground');
    });

    test('events: goals with assists, cards, subs and stoppage-time minutes', () {
      expect(full.events.length, 19);
      final firstGoal = full.events.firstWhere((e) => e.isGoal);
      expect(firstGoal.player, 'Igor Jesus');
      expect(firstGoal.assist, 'Daniel Muñoz');
      expect(full.events.any((e) => e.kind == EventKind.penaltyGoal), isTrue);
      expect(full.events.any((e) => e.kind == EventKind.yellowCard), isTrue);
      final sub = full.events.firstWhere((e) => e.kind == EventKind.substitution);
      expect(sub.assist, isNotNull, reason: 'player coming on');
      final stoppage = full.events.firstWhere((e) => e.minute == '90+3');
      expect(stoppage.sortMinute, 93);
      // Timeline is sorted.
      final minutes = full.events.map((e) => e.sortMinute).toList();
      expect(minutes, orderedEquals([...minutes]..sort()));
    });

    test('lineups with formation grid and player ratings', () {
      expect(full.lineupHome?.formation, '3-4-2-1');
      expect(full.lineupHome?.starters.length, 11);
      expect(full.lineupHome?.hasGrid, isTrue);
      expect(full.lineupHome?.starters.first.gridRow, 1);
      expect(full.lineupAway?.coach, 'Xabi Alonso');
      expect(full.playersHome.length, 20);
      expect(full.playersHome.first.rating, closeTo(7.1, 0.001));
      // "M. Gibbs-White" in the lineup maps to the rated "Morgan Gibbs-White".
      final perf = matchPerformance('M. Gibbs-White', full.playersHome);
      expect(perf?.slug, 'morgan-gibbs-white');
    });

    test('team stats incl. xG and possession', () {
      expect(full.hasStats, isTrue);
      expect(full.statsHome?.xg, closeTo(1.54, 0.001));
      expect(full.statsAway?.possession, 64);
      expect(full.statsAway?.passAccuracy, closeTo(507 * 100 / 583, 0.01));
    });

    test('prediction, odds, injuries, h2h and form', () {
      expect(full.prediction?.home, 10);
      expect(full.prediction?.advice, contains('Chelsea'));
      expect(full.prediction?.comparison.map((c) => c.label), contains('Overall'));
      expect(full.odds?.home, closeTo(1.285, 0.0001));
      final implied = full.odds!.implied;
      expect(implied.home! + implied.draw! + implied.away!, closeTo(100, 0.001));
      expect(full.injuries.length, 7);
      expect(full.h2h.length, 5);
      expect(full.h2hOfficial.first.date, DateTime(2026, 5, 4));
      expect(full.formHome.length, 8);
      expect(full.formHome.first.isFinished, isTrue, reason: 'no status, scored -> finished');
    });

    test('small competition: empty sections parse to empty/null safely', () {
      final small = MatchDetail.fromJson(fixtureMap('match_detail_small'));
      expect(small.lineupHome, isNull);
      expect(small.playersHome, isEmpty);
      expect(small.hasLineups, isFalse);
      expect(small.hasStats, isFalse, reason: 'team_stats has empty home/away objects');
      expect(small.prediction, isNull);
      expect(small.odds, isNull);
      expect(small.referee, isNull);
      expect(small.events, isNotEmpty);
      expect(small.events.first.player, isNull);
    });

    test('upcoming match has no stats and no minute', () {
      final ns = MatchDetail.fromJson(fixtureMap('match_detail_upcoming'));
      expect(ns.match.isUpcoming, isTrue);
      expect(ns.match.minute, isNull);
      expect(ns.statsHome, isNull);
      expect(ns.events, isEmpty);
    });
  });

  group('leagues', () {
    test('league list and pretty names', () {
      final leagues = listOf(fixtureData('leagues'), LeagueSummary.fromJson);
      final pl = leagues.firstWhere((l) => l.slug == 'premier-league');
      expect(pl.displayName, 'Premier League');
      expect(pl.country, 'England');
      final ucl = leagues.firstWhere((l) => l.slug == 'uefa-champions-league');
      expect(ucl.country, isNull);
      expect(ucl.countryLabel, 'International');
    });

    test('standings with form', () {
      final t = StandingsTable.fromJson(fixtureMap('standings'));
      expect(t.season, '2026/2027');
      expect(t.rows.length, 20);
      expect(t.rows.first.team.name, 'Arsenal Football Club');
      expect(t.rows.first.team.displayName, 'Arsenal');
      expect(t.rows.first.form, 'WWDDD');
      expect(t.groups.keys.single, 'premier-league');
    });

    test('league info and seasons', () {
      final info = LeagueInfo.fromJson(fixtureMap('league'));
      expect(info.countryName, 'England');
      expect(info.badge, isNotNull);
      final seasons = listOf(fixtureData('seasons'), (j) => j['label'] as String);
      expect(seasons.first, '2026/2027');
    });

    test('top scorers', () {
      final s = listOf(fixtureData('top_scorers'), TopScorer.fromJson);
      expect(s.first.name, 'Cristiano Ronaldo');
      expect(s.first.goals, greaterThan(500));
    });
  });

  group('teams and players', () {
    test('team profile: table row, fixtures split, recent form', () {
      final p = TeamProfile.fromJson(fixtureMap('team_profile'));
      expect(p.displayName, 'Chelsea');
      expect(p.club?.league?.slug, 'premier-league');
      expect(p.tableRow?.position, 10);
      expect(p.upcoming, isNotEmpty);
      expect(p.upcoming.every((f) => f.phase == MatchPhase.upcoming), isTrue);
      expect(p.results.first.startAt!.isAfter(p.results.last.startAt!), isTrue);
      final m = p.upcoming.first.toMatch(p.toRef());
      expect([m.home.slug, m.away.slug], contains('chelsea-football-club'));
      expect(p.recent.first.result, 'L');
    });

    test('national team profile includes World Cup section', () {
      final p = TeamProfile.fromJson(fixtureMap('team_profile_national'));
      expect(p.worldCup?.participated, isTrue);
      expect(p.worldCup?.coachName, 'D. Deschamps');
      expect(p.fixtures.length, greaterThan(p.club!.fixtures.length));
    });

    test('roster groups by position', () {
      final roster = listOf(fixtureData('roster'), SquadPlayer.fromJson);
      expect(roster.first.dob, DateTime(2006, 5, 5));
      expect(positionGroupOf('Midfielder'), 'Midfielders');
      expect(positionGroupOf('Attack'), 'Attackers');
      expect(positionGroupOf(null), 'Other');
    });

    test('player profile with transfers, radar and per-90 stats', () {
      final p = PlayerProfile.fromJson(fixtureMap('player_profile'));
      expect(p.name, 'Cole Palmer');
      expect(p.marketValueEur, 100000000);
      expect(p.transfers.first.feeEur, 47000000);
      expect(p.radar.length, 6);
      expect(p.stats['goals_p90'], closeTo(0.45, 0.001));
      expect(p.stats['tackles_p90'], 1);
      // The API lists form oldest first; the model keeps the newest first.
      for (var i = 1; i < p.form.length; i++) {
        expect(p.form[i - 1].date!.isBefore(p.form[i].date!), isFalse);
      }
      expect(p.form.last.rating, 7);
      expect(p.form.last.home.score, 2);
      expect(p.currentClub?.slug, 'chelsea-football-club');
    });

    test('rich player profile: trophies, injuries, season stats', () {
      final p = PlayerProfile.fromJson(fixtureMap('player_profile_rich'));
      expect(p.trophies.any((t) => t.isWinner), isTrue);
      expect(p.sidelined, isNotEmpty);
      expect(p.seasons.first.club?.slug, 'inter-miami');
      expect(p.currentClub?.slug, 'inter-miami');
    });

    test('player bio parses human date strings', () {
      final info = PlayerInfo.fromJson(fixtureMap('player'));
      expect(info.age, 24);
      expect(info.currentTeamName, 'Chelsea Football Club');
    });
  });

  group('transfers, search and World Cup', () {
    test('top transfers and seasons', () {
      final t = listOf(fixtureData('top_transfers'), Transfer.fromJson);
      expect(t.first.playerName, 'Neymar');
      expect(t.first.feeEur, 222000000);
      expect(Fmt.money(t.first.feeEur), '€222M');
      final seasons = listOf(fixtureData('transfer_seasons'), TransferSeason.fromJson);
      expect(seasons.first.label, '2026/2027');
    });

    test('search results', () {
      final r = SearchResults.fromJson(fixtureMap('search'));
      expect(r.teams.map((t) => t.slug), contains('chelsea-football-club'));
      expect(r.players, isEmpty);
    });

    test('world cup overview, groups, bracket, leaders, venues', () {
      final o = WcOverview.fromJson(fixtureMap('wc_overview'));
      expect(o.teams, 48);
      expect(o.records['fastest_goal'], isNotNull);
      final groups = listOf(fixtureData('wc_groups'), WcGroup.fromJson);
      expect(groups.length, 13);
      expect(groups.first.rows.first.points, 9);
      final rounds = listOf(fixtureData('wc_bracket'), WcRound.fromJson);
      expect(rounds.last.name, 'Final');
      expect(rounds.first.matches.first.home.flag, isNotNull);
      final leaders = WcLeaders.fromJson(fixtureMap('wc_leaders'));
      expect(leaders.scorers.first.value, 10);
      final venues = listOf(fixtureData('wc_venues'), WcVenue.fromJson);
      expect(venues, isNotEmpty);
    });
  });

  group('helpers', () {
    test('json coercion', () {
      expect(asInt('7'), 7);
      expect(asInt('64%'), 64);
      expect(asDouble('8.07'), 8.07);
      expect(asDouble('59.0%'), 59.0);
      expect(asString(''), isNull);
      expect(parseApiDateTime('2026-12-25 17:00:00+00')!.toUtc(), DateTime.utc(2026, 12, 25, 17));
      expect(parseApiDate('Sun 2002-05-05 8:00 PM EDT (UTC-04:00)'), DateTime(2002, 5, 5));
    });

    test('names', () {
      expect(shortTeamName('Association Football Club Bournemouth'), 'Bournemouth');
      expect(shortTeamName('Futbol Club Barcelona'), 'Barcelona');
      expect(shortTeamName('Inter Miami'), 'Inter Miami');
      expect(prettyLeagueName('laliga'), 'LaLiga');
      expect(prettyLeagueName('liga-mx-clausura'), 'Liga MX Clausura');
      expect(prettyLeagueName('some-new-cup'), 'Some New Cup');
      expect(prettyLeagueName('premier-league-u21'), 'Premier League U21');
      expect(prettyLeagueName('1. Deild'), '1. Deild');
    });
  });
}
