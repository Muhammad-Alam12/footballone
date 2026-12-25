import '../../core/utils/json.dart';
import 'common.dart';
import 'match.dart';

/// `/v1/player/{slug}`: bio facts.
class PlayerInfo {
  const PlayerInfo({
    required this.slug,
    required this.name,
    this.fullName,
    this.age,
    this.placeOfBirth,
    this.nationality,
    this.heightCm,
    this.weightKg,
    this.foot,
    this.position,
    this.jerseyNumber,
    this.photo,
    this.currentTeamName,
    this.currentTeamBadge,
  });

  final String slug;
  final String name;
  final String? fullName;
  final int? age;
  final String? placeOfBirth;
  final String? nationality;
  final int? heightCm;
  final int? weightKg;
  final String? foot;
  final String? position;
  final int? jerseyNumber;
  final String? photo;
  final String? currentTeamName;
  final String? currentTeamBadge;

  factory PlayerInfo.fromJson(Map<String, dynamic> j) {
    final team = asMap(j['current_team']);
    return PlayerInfo(
      slug: asString(j['slug']) ?? '',
      name: asString(j['name']) ?? '',
      fullName: asString(j['full_name']),
      age: asInt(j['age']),
      placeOfBirth: asString(j['place_of_birth']),
      nationality: asString(asMap(j['nationality'])['name']),
      heightCm: asInt(j['height_cm']),
      weightKg: asInt(j['weight_kg']),
      foot: asString(j['foot']),
      position: asString(j['position']),
      jerseyNumber: asInt(j['jersey_number']),
      photo: asString(j['photo']),
      currentTeamName: asString(team['name']),
      currentTeamBadge: asString(team['badge']),
    );
  }
}

class PlayerTransfer {
  const PlayerTransfer({
    this.from,
    this.to,
    this.fromSlug,
    this.toSlug,
    this.fromBadge,
    this.toBadge,
    this.date,
    this.type,
    this.feeEur,
    this.marketValueEur,
  });

  final String? from;
  final String? to;
  final String? fromSlug;
  final String? toSlug;
  final String? fromBadge;
  final String? toBadge;
  final DateTime? date;
  final String? type;
  final int? feeEur;
  final int? marketValueEur;

  factory PlayerTransfer.fromJson(Map<String, dynamic> j) => PlayerTransfer(
    from: asString(j['from']),
    to: asString(j['to']),
    fromSlug: asString(j['from_slug']),
    toSlug: asString(j['to_slug']),
    fromBadge: asString(j['from_badge']),
    toBadge: asString(j['to_badge']),
    date: parseApiDate(j['date']),
    type: asString(j['type']),
    feeEur: asInt(j['fee_eur']),
    marketValueEur: asInt(j['market_value_eur']),
  );
}

class Trophy {
  const Trophy({required this.league, this.place, this.season, this.country});

  final String league;
  final String? place;
  final String? season;
  final String? country;

  bool get isWinner => (place ?? '').toLowerCase().contains('winner');

  factory Trophy.fromJson(Map<String, dynamic> j) => Trophy(
    league: asString(j['league']) ?? 'Competition',
    place: asString(j['place']),
    season: asString(j['season']),
    country: asString(j['country']),
  );
}

class Sidelined {
  const Sidelined({this.type, this.start, this.end});

  final String? type;
  final DateTime? start;
  final DateTime? end;

  factory Sidelined.fromJson(Map<String, dynamic> j) =>
      Sidelined(type: asString(j['type']), start: parseApiDate(j['start']), end: parseApiDate(j['end']));
}

class SeasonStat {
  const SeasonStat({
    required this.competition,
    this.club,
    this.appearances,
    this.goals,
    this.assists,
    this.minutes,
    this.rating,
  });

  final String competition;
  final TeamRef? club;
  final int? appearances;
  final int? goals;
  final int? assists;
  final int? minutes;
  final double? rating;

  factory SeasonStat.fromJson(Map<String, dynamic> j) => SeasonStat(
    competition: asString(j['competition']) ?? 'Competition',
    club: j['club'] is Map ? TeamRef.fromJson(asMap(j['club'])) : null,
    appearances: asInt(j['appearances']),
    goals: asInt(j['goals']),
    assists: asInt(j['assists']),
    minutes: asInt(j['minutes']),
    rating: asDouble(j['rating']),
  );
}

class CareerTotals {
  const CareerTotals({this.apps, this.goals, this.assists, this.minutes});

  final int? apps;
  final int? goals;
  final int? assists;
  final int? minutes;

  factory CareerTotals.fromJson(Map<String, dynamic> j) => CareerTotals(
    apps: asInt(j['apps']),
    goals: asInt(j['goals']),
    assists: asInt(j['assists']),
    minutes: asInt(j['minutes']),
  );
}

class RadarAxis {
  const RadarAxis(this.label, this.value);

  final String label;

  /// 0-100 percentile-style score.
  final double value;
}

/// A recent appearance with the player's match rating.
class PlayerAppearance {
  const PlayerAppearance({
    required this.mid,
    required this.home,
    required this.away,
    this.date,
    this.rating,
    this.goals = 0,
    this.assists = 0,
    this.minutes,
    this.league,
    this.isHome = true,
  });

  final int mid;
  final DateTime? date;
  final double? rating;
  final int goals;
  final int assists;
  final int? minutes;
  final String? league;
  final bool isHome;
  final TeamSide home;
  final TeamSide away;

  factory PlayerAppearance.fromJson(Map<String, dynamic> j) {
    final home = asMap(j['home']);
    final away = asMap(j['away']);
    return PlayerAppearance(
      mid: asInt(j['mid']) ?? 0,
      date: parseApiDateTime(j['date'] ?? j['start_at']),
      rating: asDouble(j['rating']),
      goals: asInt(j['goals']) ?? 0,
      assists: asInt(j['assists']) ?? 0,
      minutes: asInt(j['min'] ?? j['minutes']),
      league: asString(j['league']),
      isHome: asString(j['side']) != 'away',
      home: TeamSide.fromJson({...home, 'score': j['hs'] ?? home['score']}),
      away: TeamSide.fromJson({...away, 'score': j['as'] ?? away['score']}),
    );
  }
}

/// `/v1/player/{slug}/profile`.
class PlayerProfile {
  const PlayerProfile({
    required this.slug,
    required this.name,
    this.fullName,
    this.position,
    this.photo,
    this.dob,
    this.heightCm,
    this.foot,
    this.nationality,
    this.nationalityFlag,
    this.marketValueEur,
    this.transfers = const [],
    this.sidelined = const [],
    this.trophies = const [],
    this.seasons = const [],
    this.teams = const [],
    this.career,
    this.stats = const {},
    this.radar = const [],
    this.form = const [],
    this.currentClub,
  });

  final String slug;
  final String name;
  final String? fullName;
  final String? position;
  final String? photo;
  final DateTime? dob;
  final int? heightCm;
  final String? foot;
  final String? nationality;
  final String? nationalityFlag;
  final int? marketValueEur;
  final List<PlayerTransfer> transfers;
  final List<Sidelined> sidelined;
  final List<Trophy> trophies;
  final List<SeasonStat> seasons;
  final List<TeamRef> teams;
  final CareerTotals? career;

  /// Per-90 and totals, keyed as the API names them (goals_p90, pass_acc...).
  final Map<String, num> stats;
  final List<RadarAxis> radar;
  final List<PlayerAppearance> form;
  final TeamRef? currentClub;

  factory PlayerProfile.fromJson(Map<String, dynamic> j) {
    final nat = asMap(j['nationality']);
    final stats = <String, num>{};
    asMap(j['stats']).forEach((k, v) {
      final d = asDouble(v);
      if (d != null) stats[k] = v is int ? v : d;
    });
    final radarJson = asMap(j['radar']);
    final legend = listOf(radarJson['legend'], (m) => m);
    final radar = <RadarAxis>[
      for (final l in legend)
        if (asString(l['k']) != null && asDouble(l['v']) != null)
          RadarAxis(asString(l['k'])!, asDouble(l['v'])!.clamp(0, 100).toDouble()),
    ];
    final teams = listOf(j['teams'], TeamRef.fromJson);
    final club = asMap(j['club']);
    return PlayerProfile(
      slug: asString(j['slug']) ?? '',
      name: asString(j['name']) ?? 'Unknown',
      fullName: asString(j['full_name']),
      position: asString(j['position']),
      photo: asString(j['photo']),
      dob: parseApiDate(j['dob']),
      heightCm: asInt(j['height_cm']),
      foot: asString(j['foot']),
      nationality: asString(nat['name']),
      nationalityFlag: asString(nat['flag']),
      marketValueEur: asInt(j['market_value_eur']),
      transfers: listOf(j['transfers'], PlayerTransfer.fromJson)
        ..sort((a, b) => (b.date ?? DateTime(1900)).compareTo(a.date ?? DateTime(1900))),
      sidelined: listOf(j['sidelined'], Sidelined.fromJson),
      trophies: listOf(j['trophies'], Trophy.fromJson),
      seasons: listOf(j['season'], SeasonStat.fromJson),
      teams: teams,
      career: j['career'] is Map ? CareerTotals.fromJson(asMap(j['career'])) : null,
      stats: stats,
      radar: radar,
      // The API lists form oldest first; the screen shows the latest games.
      form: listOf(j['form'], PlayerAppearance.fromJson)
        ..sort((a, b) => (b.date ?? DateTime(1900)).compareTo(a.date ?? DateTime(1900))),
      currentClub: club.isNotEmpty ? TeamRef.fromJson(club) : teams.where((t) => !t.national).firstOrNull,
    );
  }
}
