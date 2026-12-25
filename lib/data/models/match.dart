import '../../core/utils/json.dart';
import 'common.dart';

enum MatchPhase { upcoming, live, finished, postponed, cancelled, unknown }

/// Status codes follow the API-Football convention used by AlmanacStats.
MatchPhase phaseFor(String? status) {
  switch ((status ?? '').toUpperCase()) {
    case 'NS':
    case 'TBD':
      return MatchPhase.upcoming;
    case 'LIVE':
    case '1H':
    case '2H':
    case 'HT':
    case 'ET':
    case 'BT':
    case 'P':
    case 'INT':
      return MatchPhase.live;
    case 'FT':
    case 'AET':
    case 'PEN':
    case 'AWD':
    case 'WO':
      return MatchPhase.finished;
    case 'PST':
    case 'SUSP':
      return MatchPhase.postponed;
    case 'CANC':
    case 'ABD':
      return MatchPhase.cancelled;
    default:
      return MatchPhase.unknown;
  }
}

String statusLabel(String? status) {
  switch ((status ?? '').toUpperCase()) {
    case 'NS':
      return 'Scheduled';
    case 'TBD':
      return 'Time TBD';
    case 'HT':
      return 'Half-time';
    case 'FT':
      return 'Full-time';
    case 'AET':
      return 'After extra time';
    case 'PEN':
      return 'After penalties';
    case 'PST':
      return 'Postponed';
    case 'SUSP':
      return 'Suspended';
    case 'CANC':
      return 'Cancelled';
    case 'ABD':
      return 'Abandoned';
    case 'AWD':
      return 'Awarded';
    case 'WO':
      return 'Walkover';
    case 'BT':
      return 'Break';
    case 'ET':
      return 'Extra time';
    case 'P':
      return 'Penalties';
    case 'INT':
      return 'Interrupted';
    default:
      return 'Live';
  }
}

/// Table context sent with match detail (league position etc.).
class TeamContext {
  const TeamContext({this.position, this.points, this.played, this.won, this.drawn, this.lost});

  final int? position;
  final int? points;
  final int? played;
  final int? won;
  final int? drawn;
  final int? lost;

  factory TeamContext.fromJson(Map<String, dynamic> j) => TeamContext(
    position: asInt(j['position']),
    points: asInt(j['points']),
    played: asInt(j['played']),
    won: asInt(j['won']),
    drawn: asInt(j['drawn']),
    lost: asInt(j['lost']),
  );
}

/// One side of a match.
class TeamSide extends TeamRef {
  const TeamSide({
    required super.slug,
    required super.name,
    super.badge,
    super.flag,
    super.national,
    this.shortName,
    this.score,
    this.context,
  });

  final String? shortName;
  final int? score;
  final TeamContext? context;

  factory TeamSide.fromJson(Map<String, dynamic> j) => TeamSide(
    slug: asString(j['slug']) ?? '',
    name: asString(j['name']) ?? 'TBD',
    shortName: asString(j['short']),
    badge: asString(j['badge']),
    flag: asString(j['flag']),
    national: asBool(j['national']),
    score: asInt(j['score']),
    context: j['ctx'] is Map ? TeamContext.fromJson(asMap(j['ctx'])) : null,
  );
}

class VenueRef {
  const VenueRef({this.name, this.city, this.slug});

  final String? name;
  final String? city;
  final String? slug;

  bool get isEmpty => name == null && city == null;

  String get label => [name, city].whereType<String>().join(', ');

  factory VenueRef.fromJson(Map<String, dynamic> j) =>
      VenueRef(name: asString(j['name']), city: asString(j['city']), slug: asString(j['slug']));
}

/// A match as it appears in lists (live, fixtures, results, h2h, form).
class MatchSummary {
  const MatchSummary({
    required this.mid,
    required this.home,
    required this.away,
    this.id,
    this.startAt,
    this.status,
    this.minute,
    this.round,
    this.league,
    this.venue,
  });

  final String? id;
  final int mid;
  final DateTime? startAt;
  final String? status;

  /// Minute as displayed by the source ("45", "90+3").
  final String? minute;
  final String? round;
  final LeagueRef? league;
  final TeamSide home;
  final TeamSide away;
  final VenueRef? venue;

  MatchPhase get phase {
    final p = phaseFor(status);
    if (p != MatchPhase.unknown) return p;
    // Form/h2h entries carry no status: decide from score or kickoff.
    if (home.score != null && away.score != null) return MatchPhase.finished;
    return MatchPhase.upcoming;
  }

  bool get isLive => phase == MatchPhase.live;
  bool get isFinished => phase == MatchPhase.finished;
  bool get isUpcoming => phase == MatchPhase.upcoming;
  bool get hasScore => home.score != null && away.score != null;

  /// A "not started" match whose kick-off was hours ago: the source never
  /// updated it (abandoned, postponed without notice). Not shown as upcoming.
  bool isStaleUpcoming({DateTime? now}) {
    final start = startAt;
    if (!isUpcoming || start == null) return false;
    return start.isBefore((now ?? DateTime.now()).subtract(const Duration(hours: 3)));
  }

  /// "W", "D" or "L" from the point of view of [teamSlug].
  String? resultFor(String teamSlug) {
    if (!hasScore || !isFinished) return null;
    final isHome = home.slug == teamSlug;
    final isAway = away.slug == teamSlug;
    if (!isHome && !isAway) return null;
    final mine = isHome ? home.score! : away.score!;
    final theirs = isHome ? away.score! : home.score!;
    if (mine > theirs) return 'W';
    if (mine < theirs) return 'L';
    return 'D';
  }

  /// Short live clock label like "67'" or "HT".
  String get liveLabel {
    final s = (status ?? '').toUpperCase();
    if (s == 'HT') return 'HT';
    if (s == 'BT') return 'Break';
    if (s == 'P') return 'Pens';
    if (minute != null) return "$minute'";
    return 'Live';
  }

  factory MatchSummary.fromJson(Map<String, dynamic> j) {
    final minute = j['minute'];
    return MatchSummary(
      id: asString(j['id']),
      mid: asInt(j['mid']) ?? 0,
      startAt: parseApiDateTime(j['start_at']),
      status: asString(j['status']),
      minute: minute == null ? null : '$minute',
      round: asString(j['round']),
      league: j['league'] is Map ? LeagueRef.fromJson(asMap(j['league'])) : null,
      home: TeamSide.fromJson(asMap(j['home'])),
      away: TeamSide.fromJson(asMap(j['away'])),
      venue: j['venue'] is Map ? VenueRef.fromJson(asMap(j['venue'])) : null,
    );
  }
}

enum MatchScope { live, finished, upcoming }
