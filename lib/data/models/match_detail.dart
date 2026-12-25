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
    // Unused substitutes come with rating "0.00": no rating, not a 0.
    rating: (asDouble(j['rating']) ?? 0) > 0 ? asDouble(j['rating']) : null,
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

String _normName(String s) => foldText(s).replaceAll(RegExp(r'\s+'), ' ').trim();

/// How well an abbreviated lineup name ("J.  McGinn", "Alysson Edward")
/// matches a full name ("John McGinn", " Alysson Edward Franco da Rocha").
/// 0 = no match; higher is better. Symmetric: either side may be the
/// shorter form ("Alysson" vs "Alysson Edward Franco da Rocha").
int nameMatchScore(String a, String b) {
  final x = _directedScore(a, b);
  final y = _directedScore(b, a);
  return x > y ? x : y;
}

int _directedScore(String short, String full) {
  final a = _normName(short);
  final b = _normName(full);
  if (a.isEmpty || b.isEmpty) return 0;
  if (a == b) return 100;
  final at = a.split(' ');
  final bt = b.split(' ');
  final initials = at.where((t) => t.endsWith('.') && t.length <= 3).map((t) => t[0]).toList();
  final words = at.where((t) => !(t.endsWith('.') && t.length <= 3)).toList();
  if (words.isEmpty) return 0;
  bool initialsOk() => initials.every((i) => bt.any((t) => t.startsWith(i)));
  // Every word of the short name appears in the full name.
  if (words.every(bt.contains) && initialsOk()) return initials.isEmpty ? 90 : 80;
  // Surname plus a matching first initial.
  final surname = words.last;
  final hasSurname =
      bt.contains(surname) ||
      b.endsWith(' $surname') ||
      bt.any((t) => t.replaceAll('-', '') == surname.replaceAll('-', ''));
  if (hasSurname && initials.isNotEmpty && initialsOk()) return 70;
  if (hasSurname && words.length == 1 && initials.isEmpty) return 50;
  // Compound surnames: "Ruíz de Galarreta" vs "Iñigo Ruiz de Galarreta".
  if (words.length > 1 && b.contains(words.join(' '))) return 60;
  return 0;
}

/// The single best match for [name] among [items], or null when nothing
/// matches or two candidates tie.
T? bestNameMatch<T>(String name, Iterable<T> items, String Function(T item) nameOf) {
  T? best;
  var bestScore = 0;
  var tie = false;
  for (final item in items) {
    final score = nameMatchScore(name, nameOf(item));
    if (score > bestScore) {
      best = item;
      bestScore = score;
      tie = false;
    } else if (score == bestScore && score > 0) {
      tie = true;
    }
  }
  return tie ? null : best;
}

/// Finds the full-name performance entry for an abbreviated lineup name
/// ("M. Gibbs-White" -> "Morgan Gibbs-White").
PlayerPerformance? matchPerformance(String lineupName, List<PlayerPerformance> players) =>
    bestNameMatch(lineupName, players, (p) => p.name);

/// What happened to one lineup player in the match, from the timeline and
/// the per-player figures.
class LineupMarks {
  LineupMarks({this.perf});

  final PlayerPerformance? perf;
  int goals = 0;
  int ownGoals = 0;
  int assists = 0;
  bool yellow = false;
  bool red = false;

  /// Minute the player came off (starters) or came on (substitutes).
  String? subOff;
  String? subOn;

  /// The player he replaced or was replaced by.
  String? replacedBy;
  String? replaced;

  double? get rating => perf?.rating;
}

/// Lineup with players placed in pitch rows.
class PlacedLineup {
  const PlacedLineup({required this.rows, required this.fromGrid});

  /// Rows from the goalkeeper (index 0) to the forwards; each row is
  /// ordered from the team's left flank to its right.
  final List<List<LineupPlayer>> rows;

  /// True when the API's "row:col" grid was used, false for the fallback
  /// built from the formation string or from positions.
  final bool fromGrid;
}

extension TeamLineupLayout on TeamLineup {
  /// Places the starting XI on the pitch.
  ///
  /// 1. The API grid "row:col": row 1 is the goalkeeper; column 1 is the
  ///    team's LEFT flank (the API lists right-back "2:4" first and left-back
  ///    "2:1" last, e.g. Cash 2:4 / Maatsen 2:1 for Aston Villa).
  /// 2. No grid: the formation ("4-2-3-1") split over the starters in the
  ///    order the API lists them (goalkeeper, then right to left per line).
  /// 3. Neither: lines by position G / D / M / F.
  PlacedLineup? placed() {
    if (starters.isEmpty) return null;
    if (hasGrid) {
      final byRow = <int, List<LineupPlayer>>{};
      for (final p in starters) {
        byRow.putIfAbsent(p.gridRow!, () => []).add(p);
      }
      final keys = byRow.keys.toList()..sort();
      return PlacedLineup(
        rows: [for (final k in keys) byRow[k]!..sort((a, b) => a.gridCol!.compareTo(b.gridCol!))],
        fromGrid: true,
      );
    }
    final lines = RegExp(r'\d+').allMatches(formation ?? '').map((m) => int.parse(m.group(0)!)).toList();
    final sum = lines.fold<int>(0, (a, b) => a + b);
    if (lines.isNotEmpty && sum + 1 == starters.length) {
      final rows = <List<LineupPlayer>>[
        [starters.first],
      ];
      var i = 1;
      for (final n in lines) {
        // Listed right to left within a line: reverse to left-to-right.
        rows.add(starters.sublist(i, i + n).reversed.toList());
        i += n;
      }
      return PlacedLineup(rows: rows, fromGrid: false);
    }
    const order = ['G', 'D', 'M', 'F'];
    final byPos = <String, List<LineupPlayer>>{for (final o in order) o: []};
    final unknown = <LineupPlayer>[];
    for (final p in starters) {
      final pos = (p.pos ?? '').toUpperCase();
      final key = pos.isEmpty ? null : pos[0];
      key != null && byPos.containsKey(key) ? byPos[key]!.add(p) : unknown.add(p);
    }
    if (unknown.length > starters.length ~/ 2) return null; // not enough to draw a pitch
    if (unknown.isNotEmpty) byPos['M']!.addAll(unknown);
    final rows = [
      for (final o in order)
        if (byPos[o]!.isNotEmpty) byPos[o]!.reversed.toList(),
    ];
    return PlacedLineup(rows: rows, fromGrid: false);
  }

  /// Goals, cards, substitutions and ratings per player of this lineup.
  Map<LineupPlayer, LineupMarks> marks({
    required List<MatchEvent> events,
    required List<PlayerPerformance> players,
    required bool isHome,
  }) {
    final all = [...starters, ...subs];
    final map = <LineupPlayer, LineupMarks>{
      for (final p in all) p: LineupMarks(perf: matchPerformance(p.name, players)),
    };
    LineupPlayer? find(String? name) {
      if (name == null || name.trim().isEmpty) return null;
      // Events use full names; match them against the lineup's short names
      // and against the full names of the matched performances.
      return bestNameMatch<LineupPlayer>(name, all, (p) => map[p]!.perf?.name ?? p.name) ??
          bestNameMatch<LineupPlayer>(name, all, (p) => p.name);
    }

    for (final e in events) {
      // Sources disagree on which side an own goal is filed under, so it is
      // credited to whichever lineup holds the player.
      if (e.kind == EventKind.ownGoal) {
        final p = find(e.player);
        if (p != null) map[p]!.ownGoals++;
        continue;
      }
      if (e.isHome != isHome) continue;
      switch (e.kind) {
        case EventKind.goal:
        case EventKind.penaltyGoal:
          final p = find(e.player);
          if (p != null) map[p]!.goals++;
          final a = find(e.assist);
          if (a != null) map[a]!.assists++;
        case EventKind.yellowCard:
          final p = find(e.player);
          if (p != null) map[p]!.yellow = true;
        case EventKind.redCard:
        case EventKind.secondYellow:
          final p = find(e.player);
          if (p != null) map[p]!.red = true;
        case EventKind.substitution:
          // "player" goes off, "assist" comes on.
          final off = find(e.player);
          final on = find(e.assist);
          if (off != null) {
            map[off]!
              ..subOff = e.minute
              ..replacedBy = on?.name ?? e.assist?.trim();
          }
          if (on != null) {
            map[on]!
              ..subOn = e.minute
              ..replaced = off?.name ?? e.player?.trim();
          }
        default:
          break;
      }
    }
    return map;
  }
}
