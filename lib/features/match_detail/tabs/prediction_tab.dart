import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/match_detail.dart';

class PredictionTab extends StatelessWidget {
  const PredictionTab({super.key, required this.detail});

  final MatchDetail detail;

  @override
  Widget build(BuildContext context) {
    final p = detail.prediction;
    final odds = detail.odds;
    final m = detail.match;
    final theme = Theme.of(context);
    if ((p == null || (!p.hasProbabilities && p.comparison.isEmpty)) && (odds == null || odds.isEmpty)) {
      return const SizedBox(
        height: 300,
        child: EmptyView(
          icon: Icons.insights_rounded,
          title: 'No prediction for this match',
          message: 'Model probabilities are published for selected competitions only.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (p != null && p.hasProbabilities) ...[
          const SectionHeader('Win probability'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TriBar(
                    labels: [m.home.displayName, 'Draw', m.away.displayName],
                    values: [p.home ?? 0, p.draw ?? 0, p.away ?? 0],
                  ),
                  if (p.advice != null) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Icon(Icons.lightbulb_outline_rounded, size: 18, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text('Model view: ${p.advice}', style: theme.textTheme.bodyMedium)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        if (p != null && p.comparison.isNotEmpty) ...[
          const SectionHeader('Model comparison'),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                children: [
                  for (final r in p.comparison) _CompareBar(label: r.label, home: r.home ?? 0, away: r.away ?? 0),
                ],
              ),
            ),
          ),
        ],
        if (odds != null && !odds.isEmpty) ...[
          SectionHeader(odds.market == null ? 'Market odds' : 'Market odds · ${odds.market}'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  _OddsCell(label: '1 · ${m.home.displayName}', odds: odds.home, implied: odds.implied.home),
                  _OddsCell(label: 'X · Draw', odds: odds.draw, implied: odds.implied.draw),
                  _OddsCell(label: '2 · ${m.away.displayName}', odds: odds.away, implied: odds.implied.away),
                ],
              ),
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, size: 16, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Probabilities and odds are shown for information only. They are estimates, not '
                  'certainties, and GoalPulse does not offer or promote betting.',
                  style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TriBar extends StatelessWidget {
  const _TriBar({required this.labels, required this.values});

  final List<String> labels;
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const colors = [AppColors.home, AppColors.draw, AppColors.away];
    final total = values.fold<double>(0, (a, b) => a + b);
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 3; i++)
              Expanded(
                child: Column(
                  crossAxisAlignment: i == 0
                      ? CrossAxisAlignment.start
                      : (i == 1 ? CrossAxisAlignment.center : CrossAxisAlignment.end),
                  children: [
                    Text('${values[i].round()}%', style: theme.textTheme.headlineSmall?.copyWith(color: colors[i])),
                    Text(
                      labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 10,
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  if (values[i] > 0)
                    Expanded(
                      flex: total == 0 ? 1 : (values[i] * 100 / total).round().clamp(1, 100),
                      child: Container(color: colors[i]),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CompareBar extends StatelessWidget {
  const _CompareBar({required this.label, required this.home, required this.away});

  final String label;
  final double home;
  final double away;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = home + away;
    final hf = total == 0 ? 0.5 : home / total;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        children: [
          Row(
            children: [
              Text('${home.round()}%', style: theme.textTheme.labelLarge),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
              Text('${away.round()}%', style: theme.textTheme.labelLarge),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 6,
              child: Row(
                children: [
                  Expanded(
                    flex: (hf * 1000).round().clamp(1, 999),
                    child: Container(color: AppColors.home),
                  ),
                  const SizedBox(width: 3),
                  Expanded(
                    flex: ((1 - hf) * 1000).round().clamp(1, 999),
                    child: Container(color: AppColors.away),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OddsCell extends StatelessWidget {
  const _OddsCell({required this.label, required this.odds, required this.implied});

  final String label;
  final double? odds;
  final double? implied;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
            Text(odds == null ? '–' : odds!.toStringAsFixed(2), style: theme.textTheme.titleMedium),
            Text(
              implied == null ? '' : '${implied!.round()}% implied',
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.primary),
            ),
          ],
        ),
      ),
    );
  }
}
