import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/net_image.dart';
import '../../../data/models/common.dart';
import '../../../data/models/match.dart';

/// One match row: kick-off / live minute, both teams, scores.
class MatchTile extends StatelessWidget {
  const MatchTile({
    super.key,
    required this.match,
    this.showDate = false,
    this.showLeague = false,
    this.highlightTeams = const {},
  });

  final MatchSummary match;
  final bool showDate;
  final bool showLeague;
  final Set<String> highlightTeams;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = match;
    final live = m.isLive;
    final finished = m.isFinished;
    final homeWon = finished && m.hasScore && m.home.score! > m.away.score!;
    final awayWon = finished && m.hasScore && m.away.score! > m.home.score!;

    Widget left;
    if (live) {
      left = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LiveDot(),
          const SizedBox(height: 4),
          Text(
            m.liveLabel,
            style: theme.textTheme.labelMedium?.copyWith(color: AppColors.live, fontWeight: FontWeight.w900),
          ),
        ],
      );
    } else if (finished) {
      left = Text(
        (m.status ?? 'FT').toUpperCase(),
        style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      );
    } else if (m.phase == MatchPhase.postponed || m.phase == MatchPhase.cancelled) {
      left = Text(
        m.phase == MatchPhase.postponed ? 'PST' : 'CANC',
        style: theme.textTheme.labelMedium?.copyWith(color: AppColors.loss),
      );
    } else {
      left = Text(Fmt.time(m.startAt), style: theme.textTheme.labelLarge);
    }

    return InkWell(
      onTap: m.mid == 0 ? null : () => context.push('/match/${m.mid}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 52,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showDate && m.startAt != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        Fmt.dayMonth(m.startAt).replaceFirst(' ', '\n'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                  left,
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(width: 1, height: 40, color: theme.colorScheme.outlineVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showLeague && m.league != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        m.league!.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                  _TeamLine(
                    team: m.home,
                    bold: homeWon,
                    dim: awayWon,
                    highlight: highlightTeams.contains(m.home.slug),
                    live: live,
                  ),
                  const SizedBox(height: 6),
                  _TeamLine(
                    team: m.away,
                    bold: awayWon,
                    dim: homeWon,
                    highlight: highlightTeams.contains(m.away.slug),
                    live: live,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamLine extends StatelessWidget {
  const _TeamLine({
    required this.team,
    required this.bold,
    required this.dim,
    required this.highlight,
    required this.live,
  });

  final TeamSide team;
  final bool bold;
  final bool dim;
  final bool highlight;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = dim ? theme.colorScheme.onSurfaceVariant : theme.colorScheme.onSurface;
    return Row(
      children: [
        TeamBadge(url: team.crest, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            team.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: bold || highlight ? FontWeight.w800 : FontWeight.w500,
              color: color,
            ),
          ),
        ),
        if (highlight) const Icon(Icons.star_rounded, size: 14, color: AppColors.yellowCard),
        const SizedBox(width: 8),
        SizedBox(
          width: 24,
          child: Text(
            team.score?.toString() ?? '',
            textAlign: TextAlign.right,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: live ? AppColors.live : color,
            ),
          ),
        ),
      ],
    );
  }
}

/// Header row of a league section in match lists.
class LeagueHeader extends StatelessWidget {
  const LeagueHeader({super.key, required this.league, this.trailing});

  final LeagueRef league;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: league.slug == 'other' ? null : () => context.push('/league/${league.slug}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Row(
          children: [
            if (league.badge != null)
              NetImage(url: league.badge, size: 22, radius: 4, fallbackIcon: Icons.emoji_events_outlined)
            else
              FlagImage(url: league.flag, width: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: league.displayName, style: theme.textTheme.titleSmall),
                    if (league.country != null)
                      TextSpan(
                        text: '  ${league.country}',
                        style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ?trailing,
            Icon(Icons.chevron_right_rounded, size: 18, color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
