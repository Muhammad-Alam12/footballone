import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/net_image.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/match_detail.dart';

class StatsTab extends StatelessWidget {
  const StatsTab({super.key, required this.detail});

  final MatchDetail detail;

  @override
  Widget build(BuildContext context) {
    if (!detail.hasStats) {
      return SizedBox(
        height: 320,
        child: EmptyView(
          icon: Icons.query_stats_rounded,
          title: detail.match.isUpcoming ? 'Stats arrive at kick-off' : 'No statistics available',
          message: detail.match.isUpcoming
              ? 'Possession, shots and xG appear once the match is under way.'
              : 'This competition does not publish team statistics.',
        ),
      );
    }
    final h = detail.statsHome ?? const TeamStatsSide();
    final a = detail.statsAway ?? const TeamStatsSide();
    final rows = <_StatRow>[
      _StatRow('Possession', h.possession, a.possession, percent: true),
      _StatRow('Expected goals (xG)', h.xg, a.xg, decimals: 2),
      _StatRow('Total shots', h.shots, a.shots),
      _StatRow('Shots on target', h.shotsOn, a.shotsOn),
      _StatRow('Shots off target', h.shotsOff, a.shotsOff),
      _StatRow('Blocked shots', h.shotsBlocked, a.shotsBlocked),
      _StatRow('Shots inside box', h.shotsInside, a.shotsInside),
      _StatRow('Shots outside box', h.shotsOutside, a.shotsOutside),
      _StatRow('Passes', h.passes, a.passes),
      _StatRow('Accurate passes', h.passesAccurate, a.passesAccurate),
      _StatRow('Pass accuracy', h.passAccuracy, a.passAccuracy, percent: true),
      _StatRow('Corners', h.corners, a.corners),
      _StatRow('Fouls', h.fouls, a.fouls, lowerIsBetter: true),
      _StatRow('Offsides', h.offsides, a.offsides, lowerIsBetter: true),
      _StatRow('Goalkeeper saves', h.saves, a.saves),
      _StatRow('Yellow cards', h.yellow, a.yellow, lowerIsBetter: true),
      _StatRow('Red cards', h.red, a.red, lowerIsBetter: true),
    ].where((r) => r.home != null || r.away != null).toList();

    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Team stats'),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Column(
              children: [
                Row(
                  children: [
                    TeamBadge(url: detail.match.home.crest, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        detail.match.home.displayName,
                        style: theme.textTheme.labelLarge,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        detail.match.away.displayName,
                        textAlign: TextAlign.right,
                        style: theme.textTheme.labelLarge,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    TeamBadge(url: detail.match.away.crest, size: 22),
                  ],
                ),
                const SizedBox(height: 12),
                for (final r in rows) _StatBar(row: r),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StatRow {
  _StatRow(this.label, num? home, num? away, {this.percent = false, this.decimals = 0, this.lowerIsBetter = false})
    : home = home?.toDouble(),
      away = away?.toDouble();

  final String label;
  final double? home;
  final double? away;
  final bool percent;
  final int decimals;
  final bool lowerIsBetter;

  String format(double? v) {
    if (v == null) return '–';
    final s = v.toStringAsFixed(decimals);
    return percent ? '${v.round()}%' : s;
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar({required _StatRow row}) : _row = row;

  final _StatRow _row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = _row.home ?? 0;
    final a = _row.away ?? 0;
    final total = h + a;
    final hf = total == 0 ? 0.5 : h / total;
    final homeLeads = _row.lowerIsBetter ? h < a : h > a;
    final awayLeads = _row.lowerIsBetter ? a < h : a > h;
    TextStyle? valueStyle(bool lead) => theme.textTheme.titleSmall?.copyWith(
      fontWeight: lead ? FontWeight.w900 : FontWeight.w600,
      color: lead ? theme.colorScheme.onSurface : theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(width: 56, child: Text(_row.format(_row.home), style: valueStyle(homeLeads))),
              Expanded(
                child: Text(
                  _row.label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
              SizedBox(
                width: 56,
                child: Text(_row.format(_row.away), textAlign: TextAlign.right, style: valueStyle(awayLeads)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 7,
              child: Row(
                children: [
                  Expanded(
                    flex: (hf * 1000).round().clamp(1, 999),
                    child: Container(color: homeLeads ? AppColors.home : AppColors.home.withValues(alpha: 0.35)),
                  ),
                  const SizedBox(width: 3),
                  Expanded(
                    flex: ((1 - hf) * 1000).round().clamp(1, 999),
                    child: Container(color: awayLeads ? AppColors.away : AppColors.away.withValues(alpha: 0.35)),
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
