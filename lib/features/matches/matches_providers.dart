import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/providers.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/match.dart';

/// Selected day on the Matches screen (local calendar date).
final selectedDateProvider = StateProvider<DateTime>((ref) => Fmt.dateOnly(DateTime.now()));

final liveMatchesProvider = FutureProvider.autoDispose<List<MatchSummary>>(
  (ref) => ref.watch(footballDataSourceProvider).liveMatches(),
);

final featuredMatchesProvider = FutureProvider.autoDispose<List<MatchSummary>>(
  (ref) => ref.watch(footballDataSourceProvider).featuredMatches(),
);

/// Matches for a day and scope. The record key keeps equality simple.
final dayMatchesProvider = FutureProvider.autoDispose.family<List<MatchSummary>, ({DateTime date, MatchScope scope})>(
  (ref, q) => ref.watch(footballDataSourceProvider).matches(scope: q.scope, date: q.date),
);
