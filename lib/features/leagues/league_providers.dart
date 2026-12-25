import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/providers.dart';
import '../../data/models/league.dart';
import '../../data/models/match.dart';

typedef LeagueSeason = ({String slug, String? season});

final leagueInfoProvider = FutureProvider.autoDispose.family<LeagueInfo, String>(
  (ref, slug) => ref.watch(footballDataSourceProvider).league(slug),
);

final leagueSeasonsProvider = FutureProvider.autoDispose.family<List<String>, String>(
  (ref, slug) => ref.watch(footballDataSourceProvider).seasons(slug),
);

final standingsProvider = FutureProvider.autoDispose.family<StandingsTable, LeagueSeason>(
  (ref, k) => ref.watch(footballDataSourceProvider).standings(k.slug, season: k.season),
);

final leagueScorersProvider = FutureProvider.autoDispose.family<List<TopScorer>, LeagueSeason>(
  (ref, k) => ref.watch(footballDataSourceProvider).topScorers(league: k.slug, season: k.season),
);

final leagueMatchesProvider = FutureProvider.autoDispose
    .family<List<MatchSummary>, ({String slug, String? season, MatchScope scope})>((ref, k) async {
      final list = await ref
          .watch(footballDataSourceProvider)
          .matches(league: k.slug, season: k.season, scope: k.scope, limit: 200);
      list.sort((a, b) {
        final x = a.startAt ?? DateTime(2000);
        final y = b.startAt ?? DateTime(2000);
        return k.scope == MatchScope.finished ? y.compareTo(x) : x.compareTo(y);
      });
      return list;
    });
