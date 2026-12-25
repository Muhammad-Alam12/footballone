import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/league.dart';
import '../../data/models/team.dart';
import '../../data/repository/football_repository.dart';
import '../leagues/league_screen.dart';
import '../matches/widgets/match_tile.dart';

final teamProfileProvider = FutureProvider.autoDispose.family<TeamProfile, String>(
  (ref, slug) => ref.watch(footballDataSourceProvider).teamProfile(slug),
);

final teamInfoProvider = FutureProvider.autoDispose.family<TeamInfo?, String>((ref, slug) async {
  try {
    return await ref.watch(footballDataSourceProvider).team(slug);
  } catch (_) {
    return null; // optional extras
  }
});

final teamRosterProvider = FutureProvider.autoDispose.family<List<SquadPlayer>, String>(
  (ref, slug) => ref.watch(footballDataSourceProvider).teamRoster(slug),
);

class TeamScreen extends ConsumerWidget {
  const TeamScreen({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(teamProfileProvider(slug));
    return value.when(
      skipLoadingOnRefresh: true,
      skipLoadingOnReload: true,
      loading: () => Scaffold(appBar: AppBar(), body: const SkeletonDetail()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(error: e, onRetry: () => ref.invalidate(teamProfileProvider(slug))),
      ),
      data: (profile) => _TeamBody(profile: profile),
    );
  }
}

class _TeamBody extends ConsumerWidget {
  const _TeamBody({required this.profile});

  final TeamProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isFav = ref.watch(favoritesProvider.select((f) => f.hasTeam(profile.slug)));
    final info = ref.watch(teamInfoProvider(profile.slug)).valueOrNull;
    final row = profile.tableRow;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, inner) => [
            SliverAppBar(
              pinned: true,
              expandedHeight: 250,
              forceElevated: inner,
              title: inner ? Text(profile.displayName) : null,
              actions: [
                FavoriteButton(
                  isFavorite: isFav,
                  onPressed: () => ref.read(favoritesProvider.notifier).toggleTeam(profile.toRef()),
                ),
              ],
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.pin,
                background: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        theme.colorScheme.primary.withValues(alpha: 0.22),
                        theme.colorScheme.surfaceContainerLowest,
                      ],
                    ),
                  ),
                  padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 40, bottom: 56),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Hero(
                        tag: 'badge-${profile.slug}',
                        child: TeamBadge(url: profile.badge ?? profile.countryFlag, size: 72),
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          profile.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (profile.countryFlag != null) ...[
                            FlagImage(url: profile.countryFlag, width: 18),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            [
                              profile.countryName,
                              if (profile.club?.league != null && row != null)
                                '${row.position}. in ${profile.club!.league!.displayName}',
                            ].whereType<String>().join(' · '),
                            style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Overview'),
                  Tab(text: 'Matches'),
                  Tab(text: 'Squad'),
                ],
              ),
            ),
          ],
          body: TabBarView(
            children: [
              _Refreshable(
                slug: profile.slug,
                child: _Overview(profile: profile, info: info),
              ),
              _Refreshable(
                slug: profile.slug,
                child: _Matches(profile: profile),
              ),
              _SquadTab(profile: profile),
            ],
          ),
        ),
      ),
    );
  }
}

class _Refreshable extends ConsumerWidget {
  const _Refreshable({required this.slug, required this.child});

  final String slug;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () async {
        try {
          await ref.read(footballDataSourceProvider).teamProfile(slug, force: true);
        } catch (_) {}
        ref.invalidate(teamProfileProvider(slug));
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [child, const AttributionFooter()],
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.profile, required this.info});

  final TeamProfile profile;
  final TeamInfo? info;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final row = profile.tableRow;
    final next = profile.upcoming.firstOrNull;
    final founded = profile.founded ?? info?.founded;
    final venue = info?.venueName;
    final wc = profile.worldCup;
    final recentForm = profile.recent.map((r) => r.result ?? '').join();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (next != null) ...[
          const SectionHeader('Next match'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: MatchTile(match: next.toMatch(profile.toRef()), showDate: true, showLeague: true),
          ),
        ],
        if (recentForm.isNotEmpty) ...[
          const SectionHeader('Form'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FormDots(form: recentForm, max: 8, size: 26),
                  const SizedBox(height: 10),
                  for (final r in profile.recent.take(5))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 64,
                            child: Text(
                              Fmt.dayMonth(r.startAt).split(' ').skip(1).join(' '),
                              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'vs ${shortTeamName(r.opponent ?? '')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          Text(
                            '${r.goalsFor ?? '-'}–${r.goalsAgainst ?? '-'}',
                            style: theme.textTheme.labelLarge?.copyWith(color: AppColors.forResult(r.result)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        const SectionHeader('Club info'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              runSpacing: 14,
              children: [
                for (final t in [
                  InfoTile(
                    icon: Icons.flag_outlined,
                    label: 'Country',
                    value: profile.countryName ?? info?.countryName ?? '—',
                  ),
                  InfoTile(icon: Icons.cake_outlined, label: 'Founded', value: founded?.toString() ?? '—'),
                  if (venue != null) InfoTile(icon: Icons.stadium_outlined, label: 'Stadium', value: venue),
                  InfoTile(
                    icon: Icons.groups_outlined,
                    label: 'Type',
                    value: profile.national ? 'National team' : 'Club',
                  ),
                  if (profile.club?.league != null)
                    InfoTile(
                      icon: Icons.emoji_events_outlined,
                      label: 'Competition',
                      value: profile.club!.league!.displayName,
                    ),
                  if (row != null)
                    InfoTile(
                      icon: Icons.leaderboard_outlined,
                      label: 'Position',
                      value: '${row.position} · ${row.points} pts',
                    ),
                ])
                  FractionallySizedBox(
                    widthFactor: 0.5,
                    child: Padding(padding: const EdgeInsets.only(right: 8), child: t),
                  ),
              ],
            ),
          ),
        ),
        if (wc != null && wc.participated) ...[
          const SectionHeader('World Cup 2026'),
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => context.push('/worldcup'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  runSpacing: 12,
                  children: [
                    for (final t in [
                      if (wc.group != null)
                        InfoTile(
                          label: 'Group',
                          value: '${wc.group}${wc.position != null ? ' · ${wc.position}.' : ''}',
                        ),
                      if (wc.coachName != null) InfoTile(label: 'Coach', value: wc.coachName!),
                      InfoTile(label: 'Group record', value: '${wc.played ?? 0} played · ${wc.points ?? 0} pts'),
                      InfoTile(label: 'Goals', value: '${wc.goalsFor ?? 0} for · ${wc.goalsAgainst ?? 0} against'),
                      if (wc.xgFor != null)
                        InfoTile(
                          label: 'xG',
                          value:
                              '${wc.xgFor!.toStringAsFixed(2)} for · ${wc.xgAgainst?.toStringAsFixed(2) ?? '–'} against',
                        ),
                    ])
                      FractionallySizedBox(widthFactor: 0.5, child: t),
                  ],
                ),
              ),
            ),
          ),
        ],
        if ((profile.club?.table ?? const []).isNotEmpty) ...[
          SectionHeader(profile.club!.league?.displayName ?? 'Table'),
          StandingsTableView(rows: _around(profile), highlightSlug: profile.slug),
          if (profile.club?.league != null)
            Center(
              child: TextButton(
                onPressed: () => context.push('/league/${profile.club!.league!.slug}'),
                child: const Text('Full table'),
              ),
            ),
        ],
        const SectionHeader('Honours'),
        Card(
          child: profile.honours.isEmpty
              ? const ListTile(
                  leading: Icon(Icons.emoji_events_outlined),
                  title: Text('No honours on record'),
                  subtitle: Text('The data source has not published a trophy list for this team.'),
                )
              : Column(
                  children: [
                    for (final h in profile.honours)
                      ListTile(
                        leading: const Icon(Icons.emoji_events_rounded, color: AppColors.yellowCard),
                        title: Text(h.title),
                        subtitle: Text([h.place, h.season].whereType<String>().join(' · ')),
                        trailing: h.count == null ? null : Text('×${h.count}', style: theme.textTheme.titleMedium),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  /// Seven rows around the team so the table stays compact.
  static List<StandingRow> _around(TeamProfile p) {
    final table = p.club!.table;
    final i = table.indexWhere((r) => r.isMe || r.team.slug == p.slug);
    if (i < 0 || table.length <= 7) return table;
    final start = (i - 3).clamp(0, table.length - 7);
    return table.sublist(start, start + 7);
  }
}

class _Matches extends StatelessWidget {
  const _Matches({required this.profile});

  final TeamProfile profile;

  @override
  Widget build(BuildContext context) {
    final team = profile.toRef();
    final upcoming = profile.upcoming;
    final results = profile.results;
    if (upcoming.isEmpty && results.isEmpty) {
      return const SizedBox(
        height: 320,
        child: EmptyView(icon: Icons.event_busy_rounded, title: 'No fixtures available'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (upcoming.isNotEmpty) ...[
          const SectionHeader('Upcoming'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [for (final f in upcoming) MatchTile(match: f.toMatch(team), showDate: true, showLeague: true)],
            ),
          ),
        ],
        if (results.isNotEmpty) ...[
          const SectionHeader('Results'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [for (final f in results) MatchTile(match: f.toMatch(team), showDate: true, showLeague: true)],
            ),
          ),
        ],
      ],
    );
  }
}

class _SquadTab extends ConsumerWidget {
  const _SquadTab({required this.profile});

  final TeamProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roster = ref.watch(teamRosterProvider(profile.slug));
    final fallback = [...?profile.club?.squad, ...?profile.worldCup?.squad];
    return roster.when(
      skipLoadingOnRefresh: true,
      loading: () => const SkeletonList(header: false),
      error: (e, _) => fallback.isEmpty
          ? ErrorView(error: e, onRetry: () => ref.invalidate(teamRosterProvider(profile.slug)))
          : _SquadList(players: fallback),
      data: (players) => _SquadList(players: players.isEmpty ? fallback : players),
    );
  }
}

class _SquadList extends StatelessWidget {
  const _SquadList({required this.players});

  final List<SquadPlayer> players;

  @override
  Widget build(BuildContext context) {
    if (players.isEmpty) {
      return const EmptyView(icon: Icons.groups_outlined, title: 'No squad information');
    }
    final groups = FootballRepository.groupSquad(players);
    final theme = Theme.of(context);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        for (final entry in groups.entries) ...[
          SectionHeader('${entry.key} · ${entry.value.length}'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final p in entry.value)
                  ListTile(
                    onTap: () => context.push('/player/${p.slug}'),
                    leading: PlayerAvatar(url: p.photo, size: 40),
                    title: Text(p.name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      [
                        if (p.age != null) '${p.age} yrs',
                        if (p.apps != null) '${p.apps} apps',
                        if ((p.goals ?? 0) > 0) '${p.goals} goals',
                        if ((p.assists ?? 0) > 0) '${p.assists} assists',
                      ].join(' · '),
                      style: theme.textTheme.labelSmall,
                    ),
                    trailing: p.rating != null ? RatingChip(rating: p.rating) : const Icon(Icons.chevron_right_rounded),
                  ),
              ],
            ),
          ),
        ],
        const AttributionFooter(),
      ],
    );
  }
}
