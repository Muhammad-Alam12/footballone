import '../../core/utils/formatters.dart';
import '../../core/utils/json.dart';
import 'common.dart';
import 'league.dart';
import 'match.dart';

/// `/v1/team/{slug}`: static club facts.
class TeamInfo {
  const TeamInfo({
    required this.slug,
    required this.name,
    this.shortName,
    this.founded,
    this.national = false,
    this.countryName,
    this.venueName,
    this.badge,
  });

  final String slug;
  final String name;
  final String? shortName;
  final int? founded;
  final bool national;
  final String? countryName;
  final String? venueName;
  final String? badge;

  factory TeamInfo.fromJson(Map<String, dynamic> j) {
    final venue = j['venue'];
    return TeamInfo(
      slug: asString(j['slug']) ?? '',
      name: asString(j['name']) ?? '',
      shortName: asString(j['short_name']),
      founded: asInt(j['founded']),
      national: asBool(j['is_national']),
      countryName: asString(asMap(j['country'])['name']),
      venueName: venue is Map ? asString(venue['name']) : asString(venue),
      badge: asString(j['badge']) ?? asString(j['logo']),
    );
  }
}

/// A fixture in a team's schedule, seen from that team.
class TeamFixture {
  const TeamFixture({
    required this.mid,
    required this.opponent,
    required this.isHome,
    this.startAt,
    this.status,
    this.round,
    this.homeScore,
    this.awayScore,
    this.league,
  });

  final int mid;
  final DateTime? startAt;
  final String? status;
  final String? round;
  final bool isHome;
  final int? homeScore;
  final int? awayScore;
  final String? league;
  final TeamRef opponent;

  MatchPhase get phase {
    final p = phaseFor(status);
    if (p != MatchPhase.unknown) return p;
    return homeScore != null ? MatchPhase.finished : MatchPhase.upcoming;
  }

  /// Converts to a regular match so list tiles can render it.
  MatchSummary toMatch(TeamRef team) {
    final me = TeamSide(
      slug: team.slug,
      name: team.name,
      badge: team.badge,
      flag: team.flag,
      national: team.national,
      score: isHome ? homeScore : awayScore,
    );
    final them = TeamSide(
      slug: opponent.slug,
      name: opponent.name,
      badge: opponent.badge,
      flag: opponent.flag,
      national: opponent.national,
      score: isHome ? awayScore : homeScore,
    );
    return MatchSummary(
      mid: mid,
      startAt: startAt,
      status: status,
      round: round,
      league: league == null ? null : LeagueRef(slug: league!, name: league!),
      home: isHome ? me : them,
      away: isHome ? them : me,
    );
  }

  factory TeamFixture.fromJson(Map<String, dynamic> j) => TeamFixture(
    mid: asInt(j['mid']) ?? 0,
    startAt: parseApiDateTime(j['start_at']),
    status: asString(j['status']),
    round: asString(j['round']),
    isHome: asString(j['side']) != 'away',
    homeScore: asInt(j['home_score']),
    awayScore: asInt(j['away_score']),
    league: asString(j['league']),
    opponent: TeamRef.fromJson(asMap(j['opponent'])),
  );
}

class SquadPlayer {
  const SquadPlayer({
    required this.slug,
    required this.name,
    this.position,
    this.photo,
    this.dob,
    this.apps,
    this.goals,
    this.assists,
    this.rating,
  });

  final String slug;
  final String name;
  final String? position;
  final String? photo;
  final DateTime? dob;
  final int? apps;
  final int? goals;
  final int? assists;
  final double? rating;

  int? get age => Fmt.ageFrom(dob);

  /// Normalised position group used to section the squad list.
  String get positionGroup => positionGroupOf(position);

  factory SquadPlayer.fromJson(Map<String, dynamic> j) => SquadPlayer(
    slug: asString(j['slug']) ?? '',
    name: asString(j['name']) ?? 'Unknown',
    position: asString(j['position']),
    photo: asString(j['photo']),
    dob: parseApiDate(j['dob']),
    apps: asInt(j['apps']),
    goals: asInt(j['goals']),
    assists: asInt(j['assists']),
    rating: asDouble(j['rating']),
  );
}

const positionGroups = ['Goalkeepers', 'Defenders', 'Midfielders', 'Attackers', 'Other'];

String positionGroupOf(String? position) {
  final p = (position ?? '').toLowerCase();
  if (p.startsWith('goal') || p == 'g' || p == 'gk') return 'Goalkeepers';
  if (p.startsWith('def') || p == 'd') return 'Defenders';
  if (p.startsWith('mid') || p == 'm') return 'Midfielders';
  if (p.startsWith('att') || p.startsWith('for') || p == 'f') return 'Attackers';
  return 'Other';
}

class RecentResult {
  const RecentResult({this.startAt, this.goalsFor, this.goalsAgainst, this.opponent, this.league});

  final DateTime? startAt;
  final int? goalsFor;
  final int? goalsAgainst;
  final String? opponent;
  final String? league;

  String? get result {
    final f = goalsFor, a = goalsAgainst;
    if (f == null || a == null) return null;
    return f > a ? 'W' : (f < a ? 'L' : 'D');
  }

  factory RecentResult.fromJson(Map<String, dynamic> j) => RecentResult(
    startAt: parseApiDateTime(j['start_at']),
    goalsFor: asInt(j['gf']),
    goalsAgainst: asInt(j['ga']),
    opponent: asString(j['opponent']),
    league: asString(j['league']),
  );
}

class Honour {
  const Honour({required this.title, this.season, this.place, this.count});

  final String title;
  final String? season;
  final String? place;
  final int? count;

  factory Honour.fromJson(Map<String, dynamic> j) => Honour(
    title:
        asString(j['title']) ?? asString(j['name']) ?? asString(j['league']) ?? asString(j['competition']) ?? 'Honour',
    season: asString(j['season']) ?? asString(j['year']),
    place: asString(j['place']),
    count: asInt(j['count']) ?? asInt(j['times']),
  );
}

/// Club-competition part of a team profile.
class ClubSection {
  const ClubSection({
    this.league,
    this.position,
    this.table = const [],
    this.fixtures = const [],
    this.squad = const [],
  });

  final LeagueRef? league;
  final int? position;
  final List<StandingRow> table;
  final List<TeamFixture> fixtures;
  final List<SquadPlayer> squad;

  factory ClubSection.fromJson(Map<String, dynamic> j) => ClubSection(
    league: j['league'] is Map ? LeagueRef.fromJson(asMap(j['league'])) : null,
    position: asInt(j['position']),
    table: listOf(j['table'], StandingRow.fromJson),
    fixtures: listOf(j['matches'], TeamFixture.fromJson),
    squad: listOf(j['squad'], SquadPlayer.fromJson),
  );
}

/// World Cup 2026 part of a team profile (national teams).
class WorldCupTeamSection {
  const WorldCupTeamSection({
    this.group,
    this.position,
    this.coachName,
    this.played,
    this.goalsFor,
    this.goalsAgainst,
    this.points,
    this.xgFor,
    this.xgAgainst,
    this.fixtures = const [],
    this.squad = const [],
  });

  final List<TeamFixture> fixtures;
  final List<SquadPlayer> squad;
  final String? group;
  final int? position;
  final String? coachName;
  final int? played;
  final int? goalsFor;
  final int? goalsAgainst;
  final int? points;
  final double? xgFor;
  final double? xgAgainst;

  bool get participated => group != null || (played ?? 0) > 0;

  factory WorldCupTeamSection.fromJson(Map<String, dynamic> j) {
    final stats = asMap(j['stats']);
    return WorldCupTeamSection(
      group: asString(j['group']),
      position: asInt(j['position']),
      coachName: asString(asMap(j['coach'])['name']),
      played: asInt(stats['played']),
      goalsFor: asInt(stats['goals_for']),
      goalsAgainst: asInt(stats['goals_against']),
      points: asInt(stats['points']),
      xgFor: asDouble(stats['xg_for']),
      xgAgainst: asDouble(stats['xg_against']),
      fixtures: listOf(j['matches'], TeamFixture.fromJson),
      squad: listOf(j['squad'], SquadPlayer.fromJson),
    );
  }
}

/// `/v1/team/{slug}/profile`.
class TeamProfile {
  const TeamProfile({
    required this.slug,
    required this.name,
    this.shortName,
    this.badge,
    this.founded,
    this.national = false,
    this.countryName,
    this.countryFlag,
    this.club,
    this.worldCup,
    this.recent = const [],
    this.honours = const [],
  });

  final String slug;
  final String name;
  final String? shortName;
  final String? badge;
  final int? founded;
  final bool national;
  final String? countryName;
  final String? countryFlag;
  final ClubSection? club;
  final WorldCupTeamSection? worldCup;
  final List<RecentResult> recent;
  final List<Honour> honours;

  String get displayName => shortTeamName(name);

  TeamRef toRef() => TeamRef(slug: slug, name: name, badge: badge, flag: countryFlag, national: national);

  /// Club fixtures plus World Cup fixtures (national teams), de-duplicated.
  List<TeamFixture> get fixtures {
    final seen = <int>{};
    return [...?club?.fixtures, ...?worldCup?.fixtures].where((f) => seen.add(f.mid)).toList();
  }

  /// Live and future fixtures. A "not started" fixture whose kick-off was
  /// more than 3 hours ago is stale data and is left out.
  List<TeamFixture> get upcoming {
    final cutoff = DateTime.now().subtract(const Duration(hours: 3));
    return fixtures
        .where(
          (f) =>
              f.phase == MatchPhase.live ||
              (f.phase == MatchPhase.upcoming && (f.startAt == null || f.startAt!.isAfter(cutoff))),
        )
        .toList()
      ..sort((a, b) => (a.startAt ?? DateTime(2100)).compareTo(b.startAt ?? DateTime(2100)));
  }

  List<TeamFixture> get results =>
      fixtures.where((f) => f.phase == MatchPhase.finished).toList()
        ..sort((a, b) => (b.startAt ?? DateTime(1900)).compareTo(a.startAt ?? DateTime(1900)));

  StandingRow? get tableRow {
    final table = club?.table ?? const <StandingRow>[];
    for (final r in table) {
      if (r.isMe || r.team.slug == slug) return r;
    }
    return null;
  }

  factory TeamProfile.fromJson(Map<String, dynamic> j) {
    final country = asMap(j['country']);
    return TeamProfile(
      slug: asString(j['slug']) ?? '',
      name: asString(j['name']) ?? '',
      shortName: asString(j['short']),
      badge: asString(j['badge']),
      founded: asInt(j['founded']),
      national: asBool(j['national']),
      countryName: asString(country['name']),
      countryFlag: asString(country['flag']),
      club: j['club'] is Map ? ClubSection.fromJson(asMap(j['club'])) : null,
      worldCup: j['wc'] is Map ? WorldCupTeamSection.fromJson(asMap(j['wc'])) : null,
      recent: listOf(j['recent'], RecentResult.fromJson),
      honours: listOf(j['honours'], Honour.fromJson),
    );
  }
}
