import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/league.dart';
import '../leagues/league_screen.dart';

final globalScorersProvider = FutureProvider.autoDispose<List<TopScorer>>(
  (ref) => ref.watch(footballDataSourceProvider).topScorers(),
);

class TopScorersScreen extends ConsumerWidget {
  const TopScorersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(globalScorersProvider);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('All-time top scorers')),
      body: AsyncBody<List<TopScorer>>(
        value: value,
        onRetry: () => ref.invalidate(globalScorersProvider),
        data: (list) => ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                'Career goals across all competitions recorded by the data source.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            ScorerList(scorers: list),
            const AttributionFooter(),
          ],
        ),
      ),
    );
  }
}
