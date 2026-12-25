import '../../core/utils/formatters.dart';
import '../../core/utils/json.dart';

/// Minimal reference to a team (used in lists, search, transfers).
class TeamRef {
  const TeamRef({
    required this.slug,
    required this.name,
    this.badge,
    this.flag,
    this.national = false,
    this.leagueSlug,
  });

  final String slug;
  final String name;
  final String? badge;
  final String? flag;
  final bool national;

  /// Domestic league, when the source gives it (team search does).
  final String? leagueSlug;

  String get displayName => shortTeamName(name);

  /// National teams have no badge; their flag is the crest.
  String? get crest => badge ?? flag;

  factory TeamRef.fromJson(Map<String, dynamic> j) => TeamRef(
    slug: asString(j['slug']) ?? '',
    name: asString(j['name']) ?? 'Unknown',
    badge: asString(j['badge']),
    flag: asString(j['flag']),
    national: asBool(j['national']),
    leagueSlug: j['league'] is String ? asString(j['league']) : null,
  );

  Map<String, dynamic> toJson() => {'slug': slug, 'name': name, 'badge': badge, 'flag': flag, 'national': national};
}

/// Minimal reference to a competition.
class LeagueRef {
  const LeagueRef({required this.slug, required this.name, this.country, this.flag, this.badge});

  final String slug;
  final String name;
  final String? country;
  final String? flag;
  final String? badge;

  String get displayName => prettyLeagueName(name, slug: slug);

  factory LeagueRef.fromJson(Map<String, dynamic> j) => LeagueRef(
    slug: asString(j['slug']) ?? '',
    name: asString(j['name']) ?? asString(j['slug']) ?? 'Competition',
    country: asString(j['country']),
    flag: asString(j['flag']),
    badge: asString(j['badge']),
  );

  LeagueRef copyWith({String? badge}) =>
      LeagueRef(slug: slug, name: name, country: country, flag: flag, badge: badge ?? this.badge);
}

class PlayerRef {
  const PlayerRef({required this.slug, required this.name, this.photo, this.position});

  final String slug;
  final String name;
  final String? photo;
  final String? position;

  factory PlayerRef.fromJson(Map<String, dynamic> j) => PlayerRef(
    slug: asString(j['slug']) ?? '',
    name: asString(j['name']) ?? 'Unknown',
    photo: asString(j['photo']),
    position: asString(j['position']),
  );
}
