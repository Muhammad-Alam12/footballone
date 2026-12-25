import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/net_image.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/match.dart';
import '../../../data/models/match_detail.dart';
import '../../matches/widgets/match_tile.dart';

class H2HTab extends StatelessWidget {
  const H2HTab({super.key, required this.detail});

  final MatchDetail detail;

  @override
  Widget build(BuildContext context) {
    final m = detail.match;
    final hasForm = detail.formHome.isNotEmpty || detail.formAway.isNotEmpty;
    final hasH2H = detail.h2h.isNotEmpty || detail.h2hOfficial.isNotEmpty;
    if (!hasForm && !hasH2H) {
      return const SizedBox(
        height: 300,
        child: EmptyView(icon: Icons.compare_arrows_rounded, title: 'No head-to-head or form data'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasForm) ...[
          const SectionHeader('Recent form'),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  _FormLine(team: m.home, matches: detail.formHome),
                  const Divider(indent: 16, endIndent: 16),
                  _FormLine(team: m.away, matches: detail.formAway),
                ],
              ),
            ),
          ),
        ],
        if (detail.h2h.isNotEmpty) ...[
          const SectionHeader('Head-to-head'),
          _H2HSummary(home: m.home, away: m.away, matches: detail.h2h),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [for (final x in detail.h2h) MatchTile(match: x, showDate: true)]),
          ),
        ] else if (detail.h2hOfficial.isNotEmpty) ...[
          const SectionHeader('Head-to-head'),
          Card(
            child: Column(
              children: [
                for (final x in detail.h2hOfficial)
                  ListTile(
                    dense: true,
                    title: Text('${x.home}  ${x.homeScore ?? '-'} – ${x.awayScore ?? '-'}  ${x.away}'),
                    subtitle: Text(
                      [Fmt.shortDate(x.date), if (x.league != null) prettyLeagueName(x.league!)].join(' · '),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (hasForm) ...[
          SectionHeader('Last matches · ${m.home.displayName}'),
          _MatchList(matches: detail.formHome),
          SectionHeader('Last matches · ${m.away.displayName}'),
          _MatchList(matches: detail.formAway),
        ],
      ],
    );
  }
}

class _MatchList extends StatelessWidget {
  const _MatchList({required this.matches});

  final List<MatchSummary> matches;

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) return const SizedBox.shrink();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(children: [for (final x in matches.take(6)) MatchTile(match: x, showDate: true)]),
    );
  }
}

class _FormLine extends StatelessWidget {
  const _FormLine({required this.team, required this.matches});

  final TeamSide team;
  final List<MatchSummary> matches;

  @override
  Widget build(BuildContext context) {
    final form = matches.map((x) => x.resultFor(team.slug) ?? '').join();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          TeamBadge(url: team.crest, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              team.displayName,
              style: Theme.of(context).textTheme.titleSmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          FormDots(form: form, max: 6, size: 20),
        ],
      ),
    );
  }
}

class _H2HSummary extends StatelessWidget {
  const _H2HSummary({required this.home, required this.away, required this.matches});

  final TeamSide home;
  final TeamSide away;
  final List<MatchSummary> matches;

  @override
  Widget build(BuildContext context) {
    var hw = 0, d = 0, aw = 0;
    for (final x in matches) {
      switch (x.resultFor(home.slug)) {
        case 'W':
          hw++;
        case 'D':
          d++;
        case 'L':
          aw++;
      }
    }
    final theme = Theme.of(context);
    Widget cell(String n, String label, Color c) => Expanded(
      child: Column(
        children: [
          Text(n, style: theme.textTheme.headlineSmall?.copyWith(color: c)),
          Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            cell('$hw', '${home.displayName} wins', AppColors.home),
            cell('$d', 'Draws', AppColors.draw),
            cell('$aw', '${away.displayName} wins', AppColors.away),
          ],
        ),
      ),
    );
  }
}
