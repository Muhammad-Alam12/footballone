import '../../core/utils/json.dart';
import 'common.dart';
import 'league.dart';

class SearchResults {
  const SearchResults({this.leagues = const [], this.teams = const [], this.players = const []});

  final List<LeagueSummary> leagues;
  final List<TeamRef> teams;
  final List<PlayerRef> players;

  bool get isEmpty => leagues.isEmpty && teams.isEmpty && players.isEmpty;

  /// Parses the remote part (`/v1/wc/search` answers teams and players).
  factory SearchResults.fromJson(Map<String, dynamic> j) =>
      SearchResults(teams: listOf(j['teams'], TeamRef.fromJson), players: listOf(j['players'], PlayerRef.fromJson));

  SearchResults copyWith({List<LeagueSummary>? leagues, List<TeamRef>? teams, List<PlayerRef>? players}) =>
      SearchResults(leagues: leagues ?? this.leagues, teams: teams ?? this.teams, players: players ?? this.players);
}
