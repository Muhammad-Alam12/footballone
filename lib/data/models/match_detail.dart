import '../../core/utils/json.dart';
import '../../core/utils/text.dart';
import 'match.dart';

enum EventKind {
  goal,
  ownGoal,
  penaltyGoal,
  missedPenalty,
  yellowCard,
  redCard,
  secondYellow,
  substitution,
  var_,
  other,
}

/// One entry of the match timeline.
class MatchEvent {
  const MatchEvent({
    required this.isHome,
    required this.type,
    required this.kind,
    this.detail,
    this.minute,
    this.player,
    this.assist,
    this.comment,
  });

  final bool isHome;
  final String type;
  final EventKind kind;
  final String? detail;

  /// Display minute, e.g. "45" or "90+3".
  final String? minute;
  final String? player;

  /// For goals: the assisting player. For substitutions: the player coming on.
  final String? assist;
  final String? comment;

  bool get isGoal => kind == EventKind.goal || kind == EventKind.ownGoal || kind == EventKind.penaltyGoal;

  /// Sort key: "90+3" -> 93.
  int get sortMinute {
    final m = minute;
    if (m == null) return 0;
    return m.split('+').map((p) => int.tryParse(p.trim()) ?? 0).fold(0, (a, b) => a + b);
  }

  static EventKind _kind(String type, String? detail) {
    final t = type.toLowerCase();
    final d = (detail ?? '').toLowerCase();
    if (t == 'goal') {
      if (d.contains('own')) return EventKind.ownGoal;
      if (d.contains('missed')) return EventKind.missedPenalty;
      if (d.contains('penalty')) return EventKind.penaltyGoal;
      return EventKind.goal;
    }
    if (t == 'card') {
      if (d.contains('second')) return EventKind.secondYellow;
      if (d.contains('red')) return EventKind.redCard;
      return EventKind.yellowCard;
    }
    if (t == 'subst') return EventKind.substitution;
    if (t == 'var') return EventKind.var_;
    return EventKind.other;
  }

  factory MatchEvent.fromJson(Map<String, dynamic> j) {
    final type = asString(j['type']) ?? '';
    final detail = asString(j['detail']);
    final minute = j['minute'];
    return MatchEvent(
      isHome: asString(j['side']) != 'away',
      type: type,
      kind: _kind(type, detail),
      detail: detail,
      minute: minute == null ? null : '$minute',
      player: asString(j['player']),
      assist: asString(j['assist']),
      comment: asString(j['comment']),
    );
  }
}

/// Per-player figures for the match (ratings tab).
class PlayerPerformance {
  const PlayerPerformance({
    required this.slug,
    required this.name,
    this.photo,
    this.position,
    this.goals = 0,
    this.assists = 0,
    this.minutes,
    this.rating,
    this.yellow = 0,
    this.red = 0,
  });

  final String slug;
  final String name;
  final String? photo;
  final String? position;
  final int goals;
  final int assists;
  final int? minutes;
  final double? rating;
  final int yellow;
  final int red;

  factory PlayerPerformance.fromJson(Map<String, dynamic> j) => PlayerPerformance(
    slug: asString(j['slug']) ?? '',
    name: asString(j['name']) ?? 'Unknown',
    photo: asString(j['photo']),
    position: asString(j['position']),
    goals: asInt(j['goals']) ?? 0,
    assists: asInt(j['assists']) ?? 0,
    minutes: asInt(j['minutes']),
    rating: asDouble(j['rating']),
    yellow: asInt(j['yellow']) ?? 0,
    red: asInt(j['red']) ?? 0,
  );
}

class LineupPlayer {
  const LineupPlayer({required this.name, this.number, this.pos, this.gridRow, this.gridCol});

  final String name;
  final int? number;

  /// G, D, M or F.
  final String? pos;
  final int? gridRow;
  final int? gridCol;

  bool get hasGrid => gridRow != null && gridCol != null;

  factory LineupPlayer.fromJson(Map<String, dynamic> j) {
    int? row;
    int? col;
    final grid = asString(j['grid']);
    if (grid != null && grid.contains(':')) {
      final parts = grid.split(':');
      row = int.tryParse(parts[0]);
      col = int.tryParse(parts[1]);
    }
    return LineupPlayer(
      name: asString(j['name']) ?? '?',
      number: asInt(j['number']),
      pos: asString(j['pos']),
      gridRow: row,
      gridCol: col,
    );
  }
}

class TeamLineup {
  const TeamLineup({this.formation, this.coach, this.starters = const [], this.subs = const []});

  final String? formation;
  final String? coach;
  final List<LineupPlayer> starters;
  final List<LineupPlayer> subs;

  bool get isEmpty => starters.isEmpty && subs.isEmpty;

  /// The pitch view needs every starter placed on the grid.
  bool get hasGrid => starters.length >= 7 && starters.every((p) => p.hasGrid);

  factory TeamLineup.fromJson(Map<String, dynamic> j) => TeamLineup(
    formation: asString(j['formation']),
    coach: asString(j['coach']),
    starters: listOf(j['start'], LineupPlayer.fromJson),
    subs: listOf(j['subs'], LineupPlayer.fromJson),
  );
}

/// Team statistics for one side.
class TeamStatsSide {
  const TeamStatsSide({
    this.xg,
    this.possession,
    this.shots,
    this.shotsOn,
    this.shotsOff,
    this.shotsBlocked,
    this.shotsInside,
    this.shotsOutside,
    this.corners,
    this.fouls,
    this.offsides,
    this.yellow,
    this.red,
    this.saves,
    this.passes,
    this.passesAccurate,
  });

  final double? xg;
  final double? possession;
  final int? shots;
  final int? shotsOn;
  final int? shotsOff;
  final int? shotsBlocked;
  final int? shotsInside;
  final int? shotsOutside;
  final int? corners;
  final int? fouls;
  final int? offsides;
  final int? yellow;
  final int? red;
  final int? saves;
  final int? passes;
  final int? passesAccurate;

  double? get passAccuracy {
    final p = passes;
    final a = passesAccurate;
    if (p == null || a == null || p == 0) return null;
    return a * 100 / p;
  }

  bool get isEmpty => [
    xg,
    possession,
    shots,
    shotsOn,
    shotsOff,
    shotsBlocked,
    shotsInside,
    shotsOutside,
    corners,
    fouls,
    offsides,
    yellow,
    red,
    saves,
    passes,
    passesAccurate,
  ].every((v) => v == null);

  factory TeamStatsSide.fromJson(Map<String, dynamic> j) => TeamStatsSide(
    xg: asDouble(j['xg']),
    possession: asDouble(j['possession']),
    shots: asInt(j['shots']),
    shotsOn: asInt(j['shots_on']),
    shotsOff: asInt(j['shots_off']),
    shotsBlocked: asInt(j['shots_blocked']),
    shotsInside: asInt(j['shots_in']),
    shotsOutside: asInt(j['shots_out']),
    corners: asInt(j['corners']),
    fouls: asInt(j['fouls']),
    offsides: asInt(j['offsides']),
    yellow: asInt(j['yellow']),
    red: asInt(j['red']),
    saves: asInt(j['saves']),
    passes: asInt(j['passes']),
    passesAccurate: asInt(j['passes_acc']),
  );
}

class CompareRow {
  const CompareRow(this.label, this.home, this.away);

  final String label;
  final double? home;
  final double? away;
}

class Last5 {
  const Last5({this.goalsFor, this.goalsAgainst, this.form, this.att, this.def});

  final int? goalsFor;
  final int? goalsAgainst;
  final double? form;
  final double? att;
  final double? def;

  factory Last5.fromJson(Map<String, dynamic> j) => Last5(
    goalsFor: asInt(j['gf']),
    goalsAgainst: asInt(j['ga']),
    form: asDouble(j['form']),
    att: asDouble(j['att']),
    def: asDouble(j['def']),
  );
}

/// Model-based outcome probabilities. Shown for information only.
class Prediction {
  const Prediction({
    this.home,
    this.draw,
    this.away,
    this.advice,
    this.winner,
    this.comparison = const [],
    this.last5Home,
    this.last5Away,
  });

  final double? home;
  final double? draw;
  final double? away;
  final String? advice;
  final String? winner;
  final List<CompareRow> comparison;
  final Last5? last5Home;
  final Last5? last5Away;

  bool get hasProbabilities => home != null || draw != null || away != null;

  static const _labels = {
    'form': 'Form',
    'att': 'Attack',
    'def': 'Defence',
    'h2h': 'Head-to-head',
    'goals': 'Goals',
    'poisson_distribution': 'Poisson model',
    'total': 'Overall',
  };

  factory Prediction.fromJson(Map<String, dynamic> j) {
    final cmp = asMap(j['cmp']);
    final rows = <CompareRow>[];
    for (final key in _labels.keys) {
      final row = asMap(cmp[key]);
      if (row.isEmpty) continue;
      rows.add(CompareRow(_labels[key]!, asDouble(row['home']), asDouble(row['away'])));
    }
    final last5 = asMap(j['last5']);
    return Prediction(
      home: asDouble(j['home']),
      draw: asDouble(j['draw']),
      away: asDouble(j['away']),
      advice: asString(j['advice']),
      winner: asString(j['winner']),
      comparison: rows,
      last5Home: last5['home'] is Map ? Last5.fromJson(asMap(last5['home'])) : null,
      last5Away: last5['away'] is Map ? Last5.fromJson(asMap(last5['away'])) : null,
    );
  }
}

/// Decimal odds for the 1X2 market. Shown for information only.
class MatchOdds {
  const MatchOdds({this.market, this.home, this.draw, this.away});

  final String? market;
  final double? home;
  final double? draw;
  final double? away;

  bool get isEmpty => home == null && draw == null && away == null;

  /// Implied probability (%) of decimal odds, normalised for the margin.
  ({double? home, double? draw, double? away}) get implied {
    final h = home, d = draw, a = away;
    final inv = [h, d, a].map((o) => (o == null || o <= 0) ? 0.0 : 1 / o).toList();
    final total = inv.fold<double>(0, (s, v) => s + v);
    if (total == 0) return (home: null, draw: null, away: null);
    double? pct(int i) => inv[i] == 0 ? null : inv[i] * 100 / total;
    return (home: pct(0), draw: pct(1), away: pct(2));
  }

  factory MatchOdds.fromJson(Map<String, dynamic> j) => MatchOdds(
    market: asString(j['market']),
    home: asDouble(j['home']),
    draw: asDouble(j['draw']),
    away: asDouble(j['away']),
  );
}

class Injury {
  const Injury({required this.isHome, required this.player, this.reason});

  final bool isHome;
  final String player;
  final String? reason;

  factory Injury.fromJson(Map<String, dynamic> j) => Injury(
    isHome: asString(j['side']) != 'away',
    player: asString(j['player']) ?? 'Unknown',
    reason: asString(j['reason']),
  );
}

/// Head-to-head result given as plain text by the source.
class OfficialH2H {
  const OfficialH2H({this.date, required this.home, required this.away, this.homeScore, this.awayScore, this.league});

  final DateTime? date;
  final String home;
  final String away;
  final int? homeScore;
  final int? awayScore;
  final String? league;

  factory OfficialH2H.fromJson(Map<String, dynamic> j) => OfficialH2H(
    date: parseApiDate(j['date']),
    home: asString(j['home']) ?? '',
    away: asString(j['away']) ?? '',
    homeScore: asInt(j['hs']),
    awayScore: asInt(j['as']),
    league: asString(j['league']),
  );
}

class ScorePair {
  const ScorePair(this.home, this.away);

  final int? home;
  final int? away;

  bool get isEmpty => home == null || away == null;

  @override
  String toString() => '${home ?? '-'}–${away ?? '-'}';

  static ScorePair? fromJson(dynamic v) {
    final m = asMap(v);
    if (m.isEmpty) return null;
    final pair = ScorePair(asInt(m['home']), asInt(m['away']));
    return pair.isEmpty ? null : pair;
  }
}

/// Everything `/v1/match/{mid}` returns. Smaller competitions leave most
/// sections empty or null; every list here defaults to empty.
class MatchDetail {
  const MatchDetail({
    required this.match,
    this.events = const [],
    this.playersHome = const [],
    this.playersAway = const [],
    this.lineupHome,
    this.lineupAway,
    this.statsHome,
    this.statsAway,
    this.prediction,
    this.odds,
    this.injuries = const [],
    this.h2h = const [],
    this.h2hOfficial = const [],
    this.formHome = const [],
    this.formAway = const [],
    this.referee,
    this.halfTime,
    this.extraTime,
    this.penalties,
  });

  final MatchSummary match;
  final List<MatchEvent> events;
  final List<PlayerPerformance> playersHome;
  final List<PlayerPerformance> playersAway;
  final TeamLineup? lineupHome;
  final TeamLineup? lineupAway;
  final TeamStatsSide? statsHome;
  final TeamStatsSide? statsAway;
  final Prediction? prediction;
  final MatchOdds? odds;
  final List<Injury> injuries;
  final List<MatchSummary> h2h;
  final List<OfficialH2H> h2hOfficial;
  final List<MatchSummary> formHome;
  final List<MatchSummary> formAway;
  final String? referee;
  final ScorePair? halfTime;
  final ScorePair? extraTime;
  final ScorePair? penalties;

  bool get hasLineups =>
      (lineupHome != null && !lineupHome!.isEmpty) ||
      (lineupAway != null && !lineupAway!.isEmpty) ||
      playersHome.isNotEmpty ||
      playersAway.isNotEmpty;

  bool get hasStats => (statsHome != null && !statsHome!.isEmpty) || (statsAway != null && !statsAway!.isEmpty);

  factory MatchDetail.fromJson(Map<String, dynamic> j) {
    final lineups = asMap(j['lineups']);
    final stats = asMap(j['team_stats']);
    final periods = asMap(j['periods']);
    final events = listOf(j['events'], MatchEvent.fromJson)..sort((a, b) => a.sortMinute.compareTo(b.sortMinute));
    return MatchDetail(
      match: MatchSummary.fromJson(j),
      events: events,
      playersHome: listOf(j['lineup_home'], PlayerPerformance.fromJson),
      playersAway: listOf(j['lineup_away'], PlayerPerformance.fromJson),
      lineupHome: lineups['home'] is Map ? TeamLineup.fromJson(asMap(lineups['home'])) : null,
      lineupAway: lineups['away'] is Map ? TeamLineup.fromJson(asMap(lineups['away'])) : null,
      statsHome: stats['home'] is Map ? TeamStatsSide.fromJson(asMap(stats['home'])) : null,
      statsAway: stats['away'] is Map ? TeamStatsSide.fromJson(asMap(stats['away'])) : null,
      prediction: j['prediction'] is Map ? Prediction.fromJson(asMap(j['prediction'])) : null,
      odds: j['odds'] is Map ? MatchOdds.fromJson(asMap(j['odds'])) : null,
      injuries: listOf(j['injuries'], Injury.fromJson),
      h2h: listOf(j['h2h'], MatchSummary.fromJson),
      h2hOfficial: listOf(j['h2h_official'], OfficialH2H.fromJson),
      formHome: listOf(j['form_home'], MatchSummary.fromJson),
      formAway: listOf(j['form_away'], MatchSummary.fromJson),
      referee: asString(j['referee']),
      halfTime: ScorePair.fromJson(periods['ht']),
      extraTime: ScorePair.fromJson(periods['et']),
      penalties: ScorePair.fromJson(periods['pen']),
    );
  }
}

/// Finds the full-name performance entry for an abbreviated lineup name
/// ("M. Gibbs-White" -> "Morgan Gibbs-White").
PlayerPerformance? matchPerformance(String lineupName, List<PlayerPerformance> players) {
  if (players.isEmpty) return null;
  String norm(String s) => foldText(s).replaceAll(RegExp(r'\s+'), ' ').trim();
  final target = norm(lineupName);
  for (final p in players) {
    if (norm(p.name) == target) return p;
  }
  final dot = target.lastIndexOf('. ');
  final surname = dot >= 0 ? target.substring(dot + 2) : target;
  final initial = dot >= 0 ? target.substring(0, 1) : null;
  final candidates = players.where((p) {
    final n = norm(p.name);
    final words = n.split(' ');
    return n.endsWith(' $surname') || n == surname || words.contains(surname);
  }).toList();
  if (candidates.length == 1) return candidates.first;
  if (initial != null) {
    final byInitial = candidates.where((p) => norm(p.name).startsWith(initial)).toList();
    if (byInitial.length == 1) return byInitial.first;
  }
  return null;
}
