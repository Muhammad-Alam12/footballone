import 'dart:convert';
import 'dart:io';

import 'package:goalpulse/core/error/app_exception.dart';
import 'package:goalpulse/core/utils/json.dart';
import 'package:goalpulse/data/models/common.dart';
import 'package:goalpulse/data/models/league.dart';
import 'package:goalpulse/data/models/match.dart';
import 'package:goalpulse/data/models/match_detail.dart';
import 'package:goalpulse/data/models/player.dart';
import 'package:goalpulse/data/models/search.dart';
import 'package:goalpulse/data/models/team.dart';
import 'package:goalpulse/data/models/transfer.dart';
import 'package:goalpulse/data/models/world_cup.dart';
import 'package:goalpulse/data/sources/football_data_source.dart';

/// Raw body of a saved real API response.
String fixtureBody(String name) => File('test/fixtures/$name.json').readAsStringSync();

/// The `data` member of a saved response.
dynamic fixtureData(String name) => (jsonDecode(fixtureBody(name)) as Map)['data'];

Map<String, dynamic> fixtureMap(String name) => asMap(fixtureData(name));

/// Offline [FootballDataSource] that answers from the saved fixtures.
class FixtureDataSource implements FootballDataSource {
  int calls = 0;

  @override
  String get name => 'Fixtures';

  @override
  Future<List<MatchSummary>> liveMatches({bool force = false}) async {
    calls++;
    return listOf(fixtureData('live'), MatchSummary.fromJson);
  }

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
    calls++;
    return listOf(fixtureData('matches_finished'), MatchSummary.fromJson);
  }

  @override
  Future<Map<String, int>> matchCounts(DateTime date, {bool force = false}) async => const {};

  @override
  Future<List<MatchSummary>> featuredMatches({bool force = false}) async =>
      listOf(fixtureData('featured'), MatchSummary.fromJson);

  @override
  Future<MatchDetail> matchDetail(int mid, {bool force = false}) async {
    final name = switch (mid) {
      501941 => 'match_detail_small',
      502549 => 'match_detail_upcoming',
      484070 => 'match_detail_live',
      _ => 'match_detail_full',
    };
    return MatchDetail.fromJson(fixtureMap(name));
  }

  @override
  Future<List<LeagueSummary>> leagues({bool force = false}) async =>
      listOf(fixtureData('leagues'), LeagueSummary.fromJson);

  @override
  Future<LeagueInfo> league(String slug, {bool force = false}) async => LeagueInfo.fromJson(fixtureMap('league'));

  @override
  Future<StandingsTable> standings(String slug, {String? season, bool force = false}) async =>
      StandingsTable.fromJson(fixtureMap('standings'));

  @override
  Future<List<String>> seasons(String slug, {bool force = false}) async =>
      listOf(fixtureData('seasons'), (j) => j['label'] as String);

  @override
  Future<List<TopScorer>> topScorers({String? league, String? season, bool force = false}) async =>
      listOf(fixtureData('top_scorers'), TopScorer.fromJson);

  @override
  Future<List<Transfer>> topTransfers({String? season, bool force = false}) async =>
      listOf(fixtureData('top_transfers'), Transfer.fromJson);

  @override
  Future<List<TransferSeason>> transferSeasons({bool force = false}) async =>
      listOf(fixtureData('transfer_seasons'), TransferSeason.fromJson);

  @override
  Future<List<ValuedPlayer>> mostValuablePlayers({bool force = false}) async =>
      listOf(fixtureData('players'), ValuedPlayer.fromJson);

  @override
  Future<TeamInfo> team(String slug, {bool force = false}) async => TeamInfo.fromJson(fixtureMap('team'));

  @override
  Future<TeamProfile> teamProfile(String slug, {bool force = false}) async =>
      TeamProfile.fromJson(fixtureMap(slug == 'france' ? 'team_profile_national' : 'team_profile'));

  @override
  Future<List<SquadPlayer>> teamRoster(String slug, {bool force = false}) async =>
      listOf(fixtureData('roster'), SquadPlayer.fromJson);

  @override
  Future<PlayerInfo> player(String slug, {bool force = false}) async {
    if (slug != 'cole-palmer') throw const NotFoundException();
    return PlayerInfo.fromJson(fixtureMap('player'));
  }

  @override
  Future<PlayerProfile> playerProfile(String slug, {bool force = false}) async =>
      PlayerProfile.fromJson(fixtureMap(slug == 'lionel-messi' ? 'player_profile_rich' : 'player_profile'));

  @override
  Future<SearchResults> search(String query) async => SearchResults.fromJson(fixtureMap('search'));

  @override
  Future<List<TeamRef>> searchTeams(String query) async => const [];

  @override
  Future<WcOverview> worldCupOverview({bool force = false}) async => WcOverview.fromJson(fixtureMap('wc_overview'));

  @override
  Future<List<WcGroup>> worldCupGroups({bool force = false}) async =>
      listOf(fixtureData('wc_groups'), WcGroup.fromJson);

  @override
  Future<List<WcRound>> worldCupBracket({bool force = false}) async =>
      listOf(fixtureData('wc_bracket'), WcRound.fromJson);

  @override
  Future<WcLeaders> worldCupLeaders({bool force = false}) async => WcLeaders.fromJson(fixtureMap('wc_leaders'));

  @override
  Future<List<WcVenue>> worldCupVenues({bool force = false}) async =>
      listOf(fixtureData('wc_venues'), WcVenue.fromJson);

  @override
  Future<void> clearCache() async {}
}
