import '../../core/utils/json.dart';
import 'common.dart';
import 'match.dart';

class WcTeamRating {
  const WcTeamRating({required this.team, this.xg, this.possession, this.shots});

  final TeamRef team;
  final double? xg;
  final double? possession;
  final double? shots;

  factory WcTeamRating.fromJson(Map<String, dynamic> j) => WcTeamRating(
    team: TeamRef.fromJson({...j, 'national': true}),
    xg: asDouble(j['xg']),
    possession: asDouble(j['poss']),
    shots: asDouble(j['shots']),
  );
}

class WcOverview {
  const WcOverview({
    this.teams,
    this.groups,
    this.matches,
    this.played,
    this.goals,
    this.goalsPerMatch,
    this.ratings = const [],
    this.records = const {},
    this.confederations = const {},
  });

  final int? teams;
  final int? groups;
  final int? matches;
  final int? played;
  final int? goals;
  final double? goalsPerMatch;
  final List<WcTeamRating> ratings;
  final Map<String, String> records;
  final Map<String, int> confederations;

  factory WcOverview.fromJson(Map<String, dynamic> j) {
    final nums = asMap(j['nums']);
    final records = <String, String>{};
    asMap(j['records']).forEach((k, v) {
      final s = asString(v);
      if (s != null) records[k] = s;
    });
    return WcOverview(
      teams: asInt(nums['teams']),
      groups: asInt(nums['groups']),
      matches: asInt(nums['matches']),
      played: asInt(nums['played']),
      goals: asInt(nums['goals']),
      goalsPerMatch: asDouble(nums['goals_per_match']),
      ratings: listOf(j['ratings'], WcTeamRating.fromJson),
      records: records,
      confederations: {
        for (final c in listOf(j['confeds'], (m) => m))
          if (asString(c['name']) != null) asString(c['name'])!: asInt(c['count']) ?? 0,
      },
    );
  }
}

class WcGroupRow {
  const WcGroupRow({
    required this.team,
    this.played = 0,
    this.won = 0,
    this.drawn = 0,
    this.lost = 0,
    this.goalsFor = 0,
    this.goalsAgainst = 0,
    this.points = 0,
    this.advanced,
  });

  final TeamRef team;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int goalsFor;
  final int goalsAgainst;
  final int points;
  final String? advanced;

  int get goalDiff => goalsFor - goalsAgainst;

  factory WcGroupRow.fromJson(Map<String, dynamic> j) => WcGroupRow(
    team: TeamRef.fromJson({...j, 'national': true}),
    played: asInt(j['played']) ?? 0,
    won: asInt(j['won']) ?? 0,
    drawn: asInt(j['drawn']) ?? 0,
    lost: asInt(j['lost']) ?? 0,
    goalsFor: asInt(j['gf']) ?? 0,
    goalsAgainst: asInt(j['ga']) ?? 0,
    points: asInt(j['points']) ?? 0,
    advanced: asString(j['adv']),
  );
}

class WcGroup {
  const WcGroup({required this.name, this.rows = const []});

  final String name;
  final List<WcGroupRow> rows;

  factory WcGroup.fromJson(Map<String, dynamic> j) =>
      WcGroup(name: asString(j['group']) ?? '', rows: listOf(j['rows'], WcGroupRow.fromJson));
}

class WcRound {
  const WcRound({required this.name, this.matches = const []});

  final String name;
  final List<MatchSummary> matches;

  factory WcRound.fromJson(Map<String, dynamic> j) =>
      WcRound(name: asString(j['round']) ?? '', matches: listOf(j['matches'], MatchSummary.fromJson));
}

class WcLeader {
  const WcLeader({required this.slug, required this.name, this.photo, this.team, this.flag, this.value = 0});

  final String slug;
  final String name;
  final String? photo;
  final String? team;
  final String? flag;
  final int value;

  factory WcLeader.fromJson(Map<String, dynamic> j) => WcLeader(
    slug: asString(j['slug']) ?? '',
    name: asString(j['name']) ?? 'Unknown',
    photo: asString(j['photo']),
    team: asString(j['team']),
    flag: asString(j['flag']),
    value: asInt(j['value']) ?? 0,
  );
}

class WcLeaders {
  const WcLeaders({this.scorers = const [], this.assists = const [], this.yellow = const [], this.red = const []});

  final List<WcLeader> scorers;
  final List<WcLeader> assists;
  final List<WcLeader> yellow;
  final List<WcLeader> red;

  factory WcLeaders.fromJson(Map<String, dynamic> j) => WcLeaders(
    scorers: listOf(j['scorers'], WcLeader.fromJson),
    assists: listOf(j['assists'], WcLeader.fromJson),
    yellow: listOf(j['yellow'], WcLeader.fromJson),
    red: listOf(j['red'], WcLeader.fromJson),
  );
}

class WcVenue {
  const WcVenue({required this.slug, required this.name, this.city, this.country, this.flag, this.matches});

  final String slug;
  final String name;
  final String? city;
  final String? country;
  final String? flag;
  final int? matches;

  factory WcVenue.fromJson(Map<String, dynamic> j) => WcVenue(
    slug: asString(j['slug']) ?? '',
    name: asString(j['name']) ?? '',
    city: asString(j['city']),
    country: asString(j['country']),
    flag: asString(j['flag']),
    matches: asInt(j['matches']),
  );
}
