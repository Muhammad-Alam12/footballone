import '../../core/config/app_config.dart';
import '../../core/error/app_exception.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/json.dart';
import '../../core/utils/seasons.dart';
import '../../core/utils/time_zone.dart';
import '../models/common.dart';
import '../models/league.dart';
import '../models/match.dart';
import '../models/match_detail.dart';
import '../models/player.dart';
import '../models/search.dart';
import '../models/team.dart';
import '../models/transfer.dart';
import '../models/world_cup.dart';
import 'football_data_source.dart';

/// [FootballDataSource] backed by the public AlmanacStats API
/// (https://api.almanacstats.com). Requests go through [ApiClient], which
/// enforces ~1 request/second and caches every response with the TTLs in
/// [CacheTtl].
class AlmanacStatsDataSource implements FootballDataSource {
  AlmanacStatsDataSource(this._api, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final ApiClient _api;
  final DateTime Function() _clock;

  @override
  String get name => 'AlmanacStats';

  /// Largest page `/v1/matches` returns.
  static const int maxPageSize = 200;

  Future<List<T>> _list<T>(
    String path,
    T Function(Map<String, dynamic>) parse, {
    Map<String, dynamic>? query,
    required Duration ttl,
    bool force = false,
  }) async {
    final data = await _api.getData(path, query: query, ttl: ttl, force: force);
    if (data is! List) {
      if (data is Map && data['items'] is List) return listOf(data['items'], parse);
      throw const ParseException();
    }
    return listOf(data, parse);
  }

  Future<T> _object<T>(
    String path,
    T Function(Map<String, dynamic>) parse, {
    Map<String, dynamic>? query,
    required Duration ttl,
    bool force = false,
  }) async {
    final data = await _api.getData(path, query: query, ttl: ttl, force: force);
    if (data is! Map) throw const ParseException();
    try {
      return parse(asMap(data));
    } on AppException {
      rethrow;
    } catch (_) {
      throw const ParseException();
    }
  }

  String _seg(String s) => Uri.encodeComponent(s);

  @override
  Future<List<MatchSummary>> liveMatches({bool force = false}) =>
      _list('/v1/live', MatchSummary.fromJson, ttl: CacheTtl.live, force: force);

  @override
  Future<List<MatchSummary>> matches({
    MatchScope? scope,
    DateTime? date,
    String? league,
    String? season,
    String? country,
    int limit = 200,
    bool force = false,
  }) {
    final today = Fmt.dateOnly(_clock());
    final day = date == null ? null : Fmt.dateOnly(date);
    final ttl = switch (scope) {
      MatchScope.live => CacheTtl.live,
      MatchScope.finished when day != null && day.isBefore(today.subtract(const Duration(days: 1))) => CacheTtl.archive,
      _ when day != null && !day.isBefore(today.subtract(const Duration(days: 1))) && !day.isAfter(today) =>
        CacheTtl.today,
      _ => CacheTtl.fixtures,
    };
    return _list(
      '/v1/matches',
      MatchSummary.fromJson,
      query: {
        'scope': scope?.name,
        'date': day == null ? null : Fmt.apiDate(day),
        // Without tz the API cuts days at UTC midnight, so users east or
        // west of UTC lost evening/early-morning kick-offs from "today".
        'tz': day == null ? null : apiTimeZoneFor(day),
        'league': league,
        'season': season,
        'country': country,
        // The API caps a page at 200 (it has no offset); see
        // FootballRepository.dayMatches for how busy days are completed.
        'limit': limit.clamp(1, maxPageSize),
      },
      ttl: ttl,
      force: force,
    );
  }

  @override
  Future<Map<String, int>> matchCounts(DateTime date, {bool force = false}) async {
    final day = Fmt.dateOnly(date);
    final data = await _api.getData(
      '/v1/menu/counts',
      query: {'date': Fmt.apiDate(day), 'tz': apiTimeZoneFor(day)},
      ttl: CacheTtl.today,
      force: force,
    );
    final leagues = asMap(asMap(data)['leagues']);
    return {
      for (final e in leagues.entries)
        if (asInt(e.value) != null) e.key: asInt(e.value)!,
    };
  }

  @override
  Future<List<MatchSummary>> featuredMatches({bool force = false}) =>
      _list('/v1/matches/featured', MatchSummary.fromJson, ttl: CacheTtl.fixtures, force: force);

  /// Matches already seen as finished are cached for a day; anything else
  /// (upcoming or live) uses the 30-second live TTL.
  final Set<int> _finishedMatches = {};

  @override
  Future<MatchDetail> matchDetail(int mid, {bool force = false}) async {
    final ttl = _finishedMatches.contains(mid) ? CacheTtl.archive : CacheTtl.live;
    final detail = await _object('/v1/match/$mid', MatchDetail.fromJson, ttl: ttl, force: force);
    if (detail.match.isFinished) _finishedMatches.add(mid);
    return detail;
  }

  @override
  Future<List<LeagueSummary>> leagues({bool force = false}) =>
      _list('/v1/leagues', LeagueSummary.fromJson, ttl: CacheTtl.profiles, force: force);

  @override
  Future<LeagueInfo> league(String slug, {bool force = false}) =>
      _object('/v1/league/${_seg(slug)}', LeagueInfo.fromJson, ttl: CacheTtl.profiles, force: force);

  @override
  Future<StandingsTable> standings(String slug, {String? season, bool force = false}) async {
    try {
      return await _object(
        '/v1/league/${_seg(slug)}/standings',
        StandingsTable.fromJson,
        query: {'season': season},
        ttl: CacheTtl.standings,
        force: force,
      );
    } on NotFoundException {
      // Knockout cups (and seasons not started) have no table: an empty
      // table for that season, not an error screen.
      return StandingsTable(season: season);
    }
  }

  @override
  Future<List<String>> seasons(String slug, {bool force = false}) async {
    final list = await _list(
      '/v1/league/${_seg(slug)}/seasons',
      (j) => asString(j['label']) ?? '',
      ttl: CacheTtl.profiles,
      force: force,
    );
    return sortSeasons(list);
  }

  @override
  Future<List<TopScorer>> topScorers({String? league, String? season, bool force = false}) => _list(
    '/v1/top-scorers',
    TopScorer.fromJson,
    query: {'league': league, 'season': season},
    ttl: CacheTtl.standings,
    force: force,
  );

  @override
  Future<List<Transfer>> topTransfers({String? season, bool force = false}) =>
      _list('/v1/top-transfers', Transfer.fromJson, query: {'season': season}, ttl: CacheTtl.profiles, force: force);

  @override
  Future<List<TransferSeason>> transferSeasons({bool force = false}) =>
      _list('/v1/top-transfers/seasons', TransferSeason.fromJson, ttl: CacheTtl.profiles, force: force);

  @override
  Future<List<ValuedPlayer>> mostValuablePlayers({bool force = false}) =>
      _list('/v1/players', ValuedPlayer.fromJson, ttl: CacheTtl.profiles, force: force);

  @override
  Future<TeamInfo> team(String slug, {bool force = false}) =>
      _object('/v1/team/${_seg(slug)}', TeamInfo.fromJson, ttl: CacheTtl.profiles, force: force);

  /// The profile includes the team's fixtures, so it uses the fixtures TTL.
  @override
  Future<TeamProfile> teamProfile(String slug, {bool force = false}) =>
      _object('/v1/team/${_seg(slug)}/profile', TeamProfile.fromJson, ttl: CacheTtl.fixtures, force: force);

  @override
  Future<List<SquadPlayer>> teamRoster(String slug, {bool force = false}) =>
      _list('/v1/team/${_seg(slug)}/roster', SquadPlayer.fromJson, ttl: CacheTtl.profiles, force: force);

  @override
  Future<PlayerInfo> player(String slug, {bool force = false}) =>
      _object('/v1/player/${_seg(slug)}', PlayerInfo.fromJson, ttl: CacheTtl.profiles, force: force);

  @override
  Future<PlayerProfile> playerProfile(String slug, {bool force = false}) =>
      _object('/v1/player/${_seg(slug)}/profile', PlayerProfile.fromJson, ttl: CacheTtl.playerProfile, force: force);

  @override
  Future<SearchResults> search(String query) =>
      _object('/v1/wc/search', SearchResults.fromJson, query: {'q': query.trim()}, ttl: CacheTtl.profiles);

  @override
  Future<List<TeamRef>> searchTeams(String query) async {
    final data = await _api.getData('/v1/menu/teams', query: {'q': query.trim()}, ttl: CacheTtl.profiles);
    final map = asMap(data);
    return listOf(map['teams'] ?? data, TeamRef.fromJson).where((t) => t.slug.isNotEmpty).toList();
  }

  @override
  Future<WcOverview> worldCupOverview({bool force = false}) =>
      _object('/v1/wc/overview', WcOverview.fromJson, ttl: CacheTtl.standings, force: force);

  @override
  Future<List<WcGroup>> worldCupGroups({bool force = false}) =>
      _list('/v1/wc/groups', WcGroup.fromJson, ttl: CacheTtl.standings, force: force);

  @override
  Future<List<WcRound>> worldCupBracket({bool force = false}) =>
      _list('/v1/wc/bracket', WcRound.fromJson, ttl: CacheTtl.standings, force: force);

  @override
  Future<WcLeaders> worldCupLeaders({bool force = false}) =>
      _object('/v1/wc/leaders', WcLeaders.fromJson, ttl: CacheTtl.standings, force: force);

  @override
  Future<List<WcVenue>> worldCupVenues({bool force = false}) =>
      _list('/v1/wc/venues', WcVenue.fromJson, ttl: CacheTtl.profiles, force: force);

  @override
  Future<void> clearCache() => _api.clearCache();
}
