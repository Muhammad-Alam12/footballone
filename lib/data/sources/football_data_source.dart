import '../models/common.dart';
import '../models/league.dart';
import '../models/match.dart';
import '../models/match_detail.dart';
import '../models/player.dart';
import '../models/search.dart';
import '../models/team.dart';
import '../models/transfer.dart';
import '../models/world_cup.dart';

/// The contract every football backend implements.
///
/// GoalPulse ships with [AlmanacStatsDataSource]. To move to another provider
/// (for example API-Football), write a class that implements this interface,
/// map that provider's JSON onto the same models, and return it from
/// `footballDataSourceProvider` in `lib/core/providers/providers.dart`.
/// No screen needs to change.
///
/// Every method takes `force`: true skips a fresh cache entry (pull-to-refresh).
abstract interface class FootballDataSource {
  /// Short name shown in Settings (e.g. "AlmanacStats").
  String get name;

  Future<List<MatchSummary>> liveMatches({bool force = false});

  Future<List<MatchSummary>> matches({
    MatchScope? scope,
    DateTime? date,
    String? league,
    String? season,
    String? country,
    int limit = 200,
    bool force = false,
  });

  /// Number of matches per competition slug on a local calendar day (all
  /// statuses). Used to complete days with more matches than one page.
  Future<Map<String, int>> matchCounts(DateTime date, {bool force = false});

  Future<List<MatchSummary>> featuredMatches({bool force = false});

  Future<MatchDetail> matchDetail(int mid, {bool force = false});

  Future<List<LeagueSummary>> leagues({bool force = false});

  Future<LeagueInfo> league(String slug, {bool force = false});

  Future<StandingsTable> standings(String slug, {String? season, bool force = false});

  /// Season labels, newest first ("2026/2027", or "2026" for calendar-year leagues).
  Future<List<String>> seasons(String slug, {bool force = false});

  Future<List<TopScorer>> topScorers({String? league, String? season, bool force = false});

  Future<List<Transfer>> topTransfers({String? season, bool force = false});

  Future<List<TransferSeason>> transferSeasons({bool force = false});

  Future<List<ValuedPlayer>> mostValuablePlayers({bool force = false});

  Future<TeamInfo> team(String slug, {bool force = false});

  Future<TeamProfile> teamProfile(String slug, {bool force = false});

  Future<List<SquadPlayer>> teamRoster(String slug, {bool force = false});

  Future<PlayerInfo> player(String slug, {bool force = false});

  Future<PlayerProfile> playerProfile(String slug, {bool force = false});

  /// Remote search over teams and players.
  Future<SearchResults> search(String query);

  /// Team search ranked by relevance (senior clubs first). Covers clubs the
  /// general search misses (e.g. Juventus, Atlético de Madrid).
  Future<List<TeamRef>> searchTeams(String query);

  Future<WcOverview> worldCupOverview({bool force = false});
  Future<List<WcGroup>> worldCupGroups({bool force = false});
  Future<List<WcRound>> worldCupBracket({bool force = false});
  Future<WcLeaders> worldCupLeaders({bool force = false});
  Future<List<WcVenue>> worldCupVenues({bool force = false});

  Future<void> clearCache();
}

/// Helpers shared by implementations.
extension TeamRefList on List<TeamRef> {
  List<TeamRef> uniqueBySlug() {
    final seen = <String>{};
    return where((t) => seen.add(t.slug)).toList();
  }
}
