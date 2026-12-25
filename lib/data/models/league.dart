import '../../core/utils/formatters.dart';
import '../../core/utils/json.dart';
import 'common.dart';

/// Entry of `/v1/leagues`.
class LeagueSummary {
  const LeagueSummary({required this.slug, required this.name, this.id, this.country, this.badge, this.flag});

  final String? id;
  final String slug;
  final String name;

  /// Null for international competitions.
  final String? country;
  final String? badge;
  final String? flag;

  String get displayName => prettyLeagueName(name, slug: slug);
  String get countryLabel => country ?? 'International';

  LeagueRef toRef() => LeagueRef(slug: slug, name: name, country: country, flag: flag, badge: badge);

  factory LeagueSummary.fromJson(Map<String, dynamic> j) => LeagueSummary(
    id: asString(j['id']),
    slug: asString(j['slug']) ?? '',
    name: asString(j['name']) ?? asString(j['slug']) ?? 'Competition',
    country: asString(j['country']),
    badge: asString(j['badge']),
    flag: asString(j['flag']),
  );
}

/// `/v1/league/{slug}`.
class LeagueInfo {
  const LeagueInfo({required this.slug, required this.name, this.type, this.countryName, this.badge, this.founded});

  final String slug;
  final String name;
  final String? type;
  final String? countryName;
  final String? badge;
  final int? founded;

  String get displayName => prettyLeagueName(name, slug: slug);

  factory LeagueInfo.fromJson(Map<String, dynamic> j) => LeagueInfo(
    slug: asString(j['slug']) ?? '',
    name: asString(j['name']) ?? '',
    type: asString(j['type']),
    countryName: asString(asMap(j['country'])['name']),
    badge: asString(j['badge']) ?? asString(j['logo']),
    founded: asInt(j['founded']),
  );
}

class StandingRow {
  const StandingRow({
    required this.position,
    required this.team,
    this.played = 0,
    this.won = 0,
    this.drawn = 0,
    this.lost = 0,
    this.goalsFor = 0,
    this.goalsAgainst = 0,
    this.goalDiff = 0,
    this.points = 0,
    this.form,
    this.group,
    this.isMe = false,
  });

  final int position;
  final TeamRef team;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int goalsFor;
  final int goalsAgainst;
  final int goalDiff;
  final int points;

  /// Most recent results, e.g. "WWDLD".
  final String? form;
  final String? group;

  /// True in a team profile table for the team being viewed.
  final bool isMe;

  factory StandingRow.fromJson(Map<String, dynamic> j) {
    final gf = asInt(j['goals_for']) ?? 0;
    final ga = asInt(j['goals_against']) ?? 0;
    return StandingRow(
      position: asInt(j['position']) ?? 0,
      team: TeamRef.fromJson(asMap(j['team'])),
      played: asInt(j['played']) ?? 0,
      won: asInt(j['won']) ?? 0,
      drawn: asInt(j['drawn']) ?? 0,
      lost: asInt(j['lost']) ?? 0,
      goalsFor: gf,
      goalsAgainst: ga,
      goalDiff: asInt(j['goal_diff']) ?? gf - ga,
      points: asInt(j['points']) ?? 0,
      form: asString(j['form']),
      group: asString(j['group']),
      isMe: asBool(j['me']),
    );
  }
}

class StandingsTable {
  const StandingsTable({this.season, this.seasonStatus, this.country, this.rows = const []});

  final String? season;
  final String? seasonStatus;
  final String? country;
  final List<StandingRow> rows;

  /// Rows split by group (cups and split leagues have several tables).
  Map<String, List<StandingRow>> get groups {
    final map = <String, List<StandingRow>>{};
    for (final r in rows) {
      map.putIfAbsent(r.group ?? '', () => []).add(r);
    }
    return map;
  }

  factory StandingsTable.fromJson(Map<String, dynamic> j) => StandingsTable(
    season: asString(j['season']),
    seasonStatus: asString(j['season_status']),
    country: asString(j['country']),
    rows: listOf(j['standings'], StandingRow.fromJson),
  );
}

class TopScorer {
  const TopScorer({
    required this.slug,
    required this.name,
    this.position,
    this.photo,
    this.goals = 0,
    this.assists = 0,
    this.apps = 0,
  });

  final String slug;
  final String name;
  final String? position;
  final String? photo;
  final int goals;
  final int assists;
  final int apps;

  factory TopScorer.fromJson(Map<String, dynamic> j) => TopScorer(
    slug: asString(j['slug']) ?? '',
    name: asString(j['name']) ?? 'Unknown',
    position: asString(j['position']),
    photo: asString(j['photo']),
    goals: asInt(j['goals']) ?? 0,
    assists: asInt(j['assists']) ?? 0,
    apps: asInt(j['apps']) ?? 0,
  );
}
