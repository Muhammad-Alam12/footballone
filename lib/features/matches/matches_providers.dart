import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/providers.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/match.dart';
import '../../data/repository/football_repository.dart';

/// Selected day on the Matches screen (local calendar date). The screen moves
/// it forward when the app is resumed on a later day while "today" was shown.
final selectedDateProvider = StateProvider<DateTime>((ref) => Fmt.dateOnly(DateTime.now()));

final liveMatchesProvider = FutureProvider.autoDispose<List<MatchSummary>>(
  (ref) => ref.watch(footballDataSourceProvider).liveMatches(),
);

/// Featured fixtures, without old matches presented as current.
final featuredMatchesProvider = FutureProvider.autoDispose<List<MatchSummary>>((ref) async {
  final list = await ref.watch(footballDataSourceProvider).featuredMatches();
  return FootballRepository.currentFeatured(list);
});

/// Matches for a local day and scope. A stream: the first page arrives at
/// once and busy days are completed in the background.
final dayMatchesProvider = StreamProvider.autoDispose.family<List<MatchSummary>, ({DateTime date, MatchScope scope})>(
  (ref, q) => ref.watch(repositoryProvider).dayMatches(q.date, q.scope),
);
