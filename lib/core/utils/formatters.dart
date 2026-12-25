import 'package:intl/intl.dart';

/// Display helpers shared by every screen.
class Fmt {
  Fmt._();

  static final _time = DateFormat.Hm();
  static final _dayMonth = DateFormat('EEE d MMM');
  static final _full = DateFormat('EEE d MMM yyyy');
  static final _short = DateFormat('d MMM yyyy');
  static final _apiDate = DateFormat('yyyy-MM-dd');

  static String time(DateTime? d) => d == null ? '--:--' : _time.format(d);
  static String dayMonth(DateTime? d) => d == null ? '' : _dayMonth.format(d);
  static String fullDate(DateTime? d) => d == null ? '' : _full.format(d);
  static String shortDate(DateTime? d) => d == null ? '' : _short.format(d);
  static String apiDate(DateTime d) => _apiDate.format(d);

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String relativeDay(DateTime day, {DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final diff = dateOnly(day).difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == -1) return 'Yesterday';
    if (diff == 1) return 'Tomorrow';
    return DateFormat('EEE').format(day);
  }

  /// "€222M", "€47M", "€850K".
  static String money(num? eur) {
    if (eur == null || eur <= 0) return '—';
    if (eur >= 1e9) return '€${_trim(eur / 1e9)}B';
    if (eur >= 1e6) return '€${_trim(eur / 1e6)}M';
    if (eur >= 1e3) return '€${_trim(eur / 1e3)}K';
    return '€$eur';
  }

  static String _trim(num v) {
    final s = v.toStringAsFixed(v >= 100 ? 0 : 1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  static String percent(double? v) => v == null ? '—' : '${v.round()}%';

  static int? ageFrom(DateTime? dob, {DateTime? now}) {
    if (dob == null) return null;
    final n = now ?? DateTime.now();
    var age = n.year - dob.year;
    if (n.month < dob.month || (n.month == dob.month && n.day < dob.day)) age--;
    return age;
  }
}

/// Makes the API's long legal names readable ("Chelsea Football Club" ->
/// "Chelsea", "Association Football Club Bournemouth" -> "Bournemouth").
String shortTeamName(String name) {
  var s = name.trim();
  const prefixes = [
    'Association Football Club ',
    'Futbol Club ',
    'Football Club ',
    'Fußball-Club ',
    'Associazione Calcio ',
    'Sport Lisboa e ',
  ];
  for (final p in prefixes) {
    if (s.startsWith(p) && s.length > p.length + 2) s = s.substring(p.length);
  }
  const suffixes = [
    ' Association Football Club',
    ' Football Club',
    ' Futbol Club',
    ' Club de Fútbol',
    ' Club de Futbol',
  ];
  for (final suf in suffixes) {
    if (s.endsWith(suf) && s.length > suf.length + 2) {
      s = s.substring(0, s.length - suf.length);
    }
  }
  return s;
}

const _leagueNames = {
  'premier-league': 'Premier League',
  'laliga': 'LaLiga',
  'serie-a': 'Serie A',
  'bundesliga': 'Bundesliga',
  'ligue-1': 'Ligue 1',
  'uefa-champions-league': 'UEFA Champions League',
  'uefa-champions-league-qualifying': 'UEFA Champions League Qualifying',
  'uefa-europa-league': 'UEFA Europa League',
  'uefa-europa-league-qualifying': 'UEFA Europa League Qualifying',
  'uefa-conference-league': 'UEFA Conference League',
  'uefa-conference-league-qualifiers': 'UEFA Conference League Qualifiers',
  'uefa-super-cup': 'UEFA Super Cup',
  'world-cup': 'FIFA World Cup',
  'fifa-klub-wm': 'FIFA Club World Cup',
  'copa-america': 'Copa América',
  'copa-del-rey': 'Copa del Rey',
  'dfb-pokal': 'DFB-Pokal',
  'eredivisie': 'Eredivisie',
  'liga-portugal': 'Liga Portugal',
  'major-league-soccer': 'Major League Soccer',
  'saudi-pro-league': 'Saudi Pro League',
  'super-lig': 'Süper Lig',
  'scottish-premiership': 'Scottish Premiership',
  'jupiler-pro-league': 'Jupiler Pro League',
  'a-league-men': 'A-League Men',
  'campeonato-brasileiro-serie-a': 'Brasileirão Série A',
  'community-shield': 'Community Shield',
  'italy-cup': 'Coppa Italia',
  'supercopa': 'Supercopa de España',
  'supercoppa-italiana': 'Supercoppa Italiana',
  'trophee-des-champions': 'Trophée des Champions',
  'knvb-beker': 'KNVB Beker',
  'johan-cruijff-schaal': 'Johan Cruijff Schaal',
  'pko-bp-ekstraklasa': 'PKO BP Ekstraklasa',
  'premier-liga': 'Premier Liga',
  'super-league-1': 'Super League 1',
  'supersport-hnl': 'SuperSport HNL',
  'super-liga-srbije': 'Super Liga Srbije',
  'liga-mx-clausura': 'Liga MX Clausura',
  'torneo-apertura': 'Torneo Apertura',
  'chance-liga': 'Chance Liga',
};

/// Some competitions come back with their slug as the name; prettify it.
String prettyLeagueName(String name, {String? slug}) {
  final known = _leagueNames[slug ?? name] ?? _leagueNames[name];
  if (known != null) return known;
  final looksLikeSlug = RegExp(r'^[a-z0-9]+(-[a-z0-9]+)+$').hasMatch(name) || RegExp(r'^[a-z0-9]+$').hasMatch(name);
  if (!looksLikeSlug) return name;
  const acronyms = {
    'mx',
    'fa',
    'mls',
    'usl',
    'afc',
    'caf',
    'cfa',
    'uefa',
    'fifa',
    'nwsl',
    'hnl',
    'psl',
    'npl',
    'ii',
    'iii',
  };
  return name
      .split('-')
      .where((w) => w.isNotEmpty)
      .map(
        (w) => acronyms.contains(w) || RegExp(r'^u\d{2}$').hasMatch(w)
            ? w.toUpperCase()
            : '${w[0].toUpperCase()}${w.substring(1)}',
      )
      .join(' ');
}
