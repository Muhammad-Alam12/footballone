import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/match.dart';
import '../../data/models/world_cup.dart';

final wcOverviewProvider = FutureProvider.autoDispose<WcOverview>(
  (ref) => ref.watch(footballDataSourceProvider).worldCupOverview(),
);
final wcGroupsProvider = FutureProvider.autoDispose<List<WcGroup>>(
  (ref) => ref.watch(footballDataSourceProvider).worldCupGroups(),
);
final wcBracketProvider = FutureProvider.autoDispose<List<WcRound>>(
  (ref) => ref.watch(footballDataSourceProvider).worldCupBracket(),
);
final wcLeadersProvider = FutureProvider.autoDispose<WcLeaders>(
  (ref) => ref.watch(footballDataSourceProvider).worldCupLeaders(),
);
final wcVenuesProvider = FutureProvider.autoDispose<List<WcVenue>>(
  (ref) => ref.watch(footballDataSourceProvider).worldCupVenues(),
);

class WorldCupScreen extends StatelessWidget {
  const WorldCupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('World Cup 2026'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Groups'),
              Tab(text: 'Bracket'),
              Tab(text: 'Leaders'),
              Tab(text: 'Venues'),
            ],
          ),
        ),
        body: const TabBarView(children: [_Overview(), _Groups(), _Bracket(), _Leaders(), _Venues()]),
      ),
    );
  }
}

class _Overview extends ConsumerWidget {
  const _Overview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return AsyncBody<WcOverview>(
      value: ref.watch(wcOverviewProvider),
      onRetry: () => ref.invalidate(wcOverviewProvider),
      data: (o) => ListView(
        children: [
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(colors: [AppColors.greenDark, AppColors.navy600]),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.emoji_events_rounded, color: AppColors.yellowCard, size: 36),
                const SizedBox(height: 8),
                Text('FIFA World Cup 2026', style: theme.textTheme.titleLarge?.copyWith(color: Colors.white)),
                Text(
                  'Canada · Mexico · United States',
                  style: theme.textTheme.labelMedium?.copyWith(color: Colors.white70),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 22,
                  runSpacing: 10,
                  children: [
                    _Big('${o.teams ?? '–'}', 'teams'),
                    _Big('${o.played ?? 0}/${o.matches ?? '–'}', 'matches'),
                    _Big('${o.goals ?? '–'}', 'goals'),
                    _Big(o.goalsPerMatch?.toStringAsFixed(2) ?? '–', 'goals / match'),
                  ],
                ),
              ],
            ),
          ),
          if (o.records.isNotEmpty) ...[
            const SectionHeader('Records'),
            Card(
              child: Column(
                children: [
                  for (final e in o.records.entries)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.bolt_rounded, color: AppColors.yellowCard),
                      title: Text(_recordLabel(e.key)),
                      subtitle: Text(e.value, style: theme.textTheme.bodyMedium),
                    ),
                ],
              ),
            ),
          ],
          if (o.ratings.isNotEmpty) ...[
            const SectionHeader('Team performance (per match)'),
            Card(
              child: Column(
                children: [
                  for (final r in o.ratings)
                    ListTile(
                      dense: true,
                      onTap: () => context.push('/team/${r.team.slug}'),
                      leading: FlagImage(url: r.team.flag, width: 28),
                      title: Text(
                        r.team.name,
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      trailing: Text(
                        'xG ${r.xg?.toStringAsFixed(2) ?? '–'} · ${r.possession?.round() ?? '–'}% · ${r.shots?.round() ?? '–'} shots',
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (o.confederations.isNotEmpty) ...[
            const SectionHeader('Teams by confederation'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final e in o.confederations.entries) Chip(label: Text('${e.key} · ${e.value}'))],
              ),
            ),
          ],
          const AttributionFooter(),
        ],
      ),
    );
  }

  static String _recordLabel(String key) => switch (key) {
    'fastest_goal' => 'Fastest goal',
    'most_goals_match' => 'Most goals in a match',
    'cards' => 'Cards shown',
    _ => key.replaceAll('_', ' '),
  };
}

class _Big extends StatelessWidget {
  const _Big(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: theme.textTheme.headlineSmall?.copyWith(color: Colors.white)),
        Text(label, style: theme.textTheme.labelSmall?.copyWith(color: Colors.white70)),
      ],
    );
  }
}

class _Groups extends ConsumerWidget {
  const _Groups();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final small = theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return AsyncBody<List<WcGroup>>(
      value: ref.watch(wcGroupsProvider),
      onRetry: () => ref.invalidate(wcGroupsProvider),
      data: (groups) => ListView(
        children: [
          for (final g in groups) ...[
            SectionHeader(g.name.length <= 2 ? 'Group ${g.name}' : g.name),
            Card(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                    child: Row(
                      children: [
                        Expanded(child: Text('Team', style: small)),
                        for (final h in ['P', 'W', 'D', 'L', 'GD', 'Pts'])
                          SizedBox(
                            width: 30,
                            child: Text(h, textAlign: TextAlign.center, style: small),
                          ),
                      ],
                    ),
                  ),
                  for (var i = 0; i < g.rows.length; i++)
                    InkWell(
                      onTap: () => context.push('/team/${g.rows[i].team.slug}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 20,
                              child: Text(
                                '${i + 1}',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: i < 2 ? theme.colorScheme.primary : null,
                                ),
                              ),
                            ),
                            FlagImage(url: g.rows[i].team.flag, width: 24),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                g.rows[i].team.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                            for (final v in [
                              g.rows[i].played,
                              g.rows[i].won,
                              g.rows[i].drawn,
                              g.rows[i].lost,
                              g.rows[i].goalDiff,
                            ])
                              SizedBox(
                                width: 30,
                                child: Text('$v', textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                              ),
                            SizedBox(
                              width: 30,
                              child: Text(
                                '${g.rows[i].points}',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w900),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const AttributionFooter(),
        ],
      ),
    );
  }
}

class _Bracket extends ConsumerWidget {
  const _Bracket();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return AsyncBody<List<WcRound>>(
      value: ref.watch(wcBracketProvider),
      onRetry: () => ref.invalidate(wcBracketProvider),
      data: (rounds) {
        if (rounds.isEmpty) {
          return const EmptyView(icon: Icons.account_tree_outlined, title: 'Bracket not available yet');
        }
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final r in rounds)
                SizedBox(
                  width: 220,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          r.name.toUpperCase(),
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          shrinkWrap: false,
                          children: [for (final m in r.matches) _BracketMatch(match: m)],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _BracketMatch extends StatelessWidget {
  const _BracketMatch({required this.match});

  final MatchSummary match;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = match;
    Widget line(TeamSide t, bool winner) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          FlagImage(url: t.flag, width: 20),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              t.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(fontWeight: winner ? FontWeight.w900 : FontWeight.w500),
            ),
          ),
          Text(t.score?.toString() ?? '', style: theme.textTheme.labelLarge),
        ],
      ),
    );
    final hw = m.hasScore && m.home.score! > m.away.score!;
    final aw = m.hasScore && m.away.score! > m.home.score!;
    return Card(
      margin: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/match/${m.mid}'),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${Fmt.dayMonth(m.startAt)} · ${m.status ?? ''}',
                style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              line(m.home, hw),
              line(m.away, aw),
            ],
          ),
        ),
      ),
    );
  }
}

class _Leaders extends ConsumerStatefulWidget {
  const _Leaders();

  @override
  ConsumerState<_Leaders> createState() => _LeadersState();
}

class _LeadersState extends ConsumerState<_Leaders> {
  int _kind = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const labels = ['Goals', 'Assists', 'Yellow', 'Red'];
    return AsyncBody<WcLeaders>(
      value: ref.watch(wcLeadersProvider),
      onRetry: () => ref.invalidate(wcLeadersProvider),
      data: (l) {
        final list = [l.scorers, l.assists, l.yellow, l.red][_kind];
        return ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Wrap(
                spacing: 6,
                children: [
                  for (var i = 0; i < labels.length; i++)
                    ChoiceChip(
                      label: Text(labels[i]),
                      selected: _kind == i,
                      onSelected: (_) => setState(() => _kind = i),
                    ),
                ],
              ),
            ),
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < list.length; i++)
                    ListTile(
                      onTap: () => context.push('/player/${list[i].slug}'),
                      leading: SizedBox(
                        width: 70,
                        child: Row(
                          children: [
                            SizedBox(width: 26, child: Text('${i + 1}', style: theme.textTheme.titleSmall)),
                            PlayerAvatar(url: list[i].photo, size: 40),
                          ],
                        ),
                      ),
                      title: Text(
                        list[i].name,
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Row(
                        children: [
                          FlagImage(url: list[i].flag, width: 16),
                          const SizedBox(width: 6),
                          Text(list[i].team ?? ''),
                        ],
                      ),
                      trailing: Text(
                        '${list[i].value}',
                        style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.primary),
                      ),
                    ),
                ],
              ),
            ),
            const AttributionFooter(),
          ],
        );
      },
    );
  }
}

class _Venues extends ConsumerWidget {
  const _Venues();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncBody<List<WcVenue>>(
      value: ref.watch(wcVenuesProvider),
      onRetry: () => ref.invalidate(wcVenuesProvider),
      data: (venues) => ListView(
        children: [
          Card(
            child: Column(
              children: [
                for (final v in venues)
                  ListTile(
                    leading: const Icon(Icons.stadium_rounded),
                    title: Text(v.name),
                    subtitle: Row(
                      children: [
                        FlagImage(url: v.flag, width: 16),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            [v.city, v.country].whereType<String>().join(', '),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    trailing: v.matches == null ? null : Text('${v.matches} matches'),
                  ),
              ],
            ),
          ),
          const AttributionFooter(),
        ],
      ),
    );
  }
}
