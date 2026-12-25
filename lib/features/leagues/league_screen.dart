import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/seasons.dart';
import '../../core/providers/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/common.dart';
import '../../data/models/league.dart';
import '../../data/models/match.dart';
import '../matches/widgets/match_tile.dart';
import 'league_providers.dart';

class LeagueScreen extends ConsumerStatefulWidget {
  const LeagueScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<LeagueScreen> createState() => _LeagueScreenState();
}

class _LeagueScreenState extends ConsumerState<LeagueScreen> {
  /// Season the user picked; null = the current season.
  String? _season;

  @override
  Widget build(BuildContext context) {
    final slug = widget.slug;
    final summary = ref.watch(leagueIndexProvider)[slug];
    final info = ref.watch(leagueInfoProvider(slug)).valueOrNull;
    final seasonsValue = ref.watch(leagueSeasonsProvider(slug));
    final seasons = seasonsValue.valueOrNull ?? const <String>[];
    // Without an explicit season the API answers with its own default, which
    // was all-time top scorers, last season's results mixed in, and a
    // finished 2024/25 table for cups. Always ask for the current season.
    final season = _season ?? currentSeason(seasons);
    final seasonsReady = seasonsValue.hasValue || seasonsValue.hasError;
    final name = info?.displayName ?? summary?.displayName ?? prettyLeagueName(slug, slug: slug);
    final badge = info?.badge ?? summary?.badge;
    final country = info?.countryName ?? summary?.country;
    final isFav = ref.watch(favoritesProvider.select((f) => f.hasLeague(slug)));
    final theme = Theme.of(context);

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Row(
            children: [
              NetImage(url: badge ?? summary?.flag, size: 32, fallbackIcon: Icons.emoji_events_outlined),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                      [country ?? 'International', season].whereType<String>().join(' · '),
                      style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            if (seasons.length > 1)
              PopupMenuButton<String>(
                tooltip: 'Season',
                icon: const Icon(Icons.date_range_rounded),
                initialValue: season,
                onSelected: (s) => setState(() => _season = s == currentSeason(seasons) ? null : s),
                itemBuilder: (context) => [for (final s in seasons) PopupMenuItem(value: s, child: Text(s))],
              ),
            FavoriteButton(
              isFavorite: isFav,
              onPressed: () => ref
                  .read(favoritesProvider.notifier)
                  .toggleLeague(LeagueRef(slug: slug, name: name, country: country, badge: badge, flag: summary?.flag)),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Standings'),
              Tab(text: 'Fixtures'),
              Tab(text: 'Results'),
              Tab(text: 'Top scorers'),
            ],
          ),
        ),
        body: !seasonsReady
            ? const SkeletonList(header: false)
            : TabBarView(
                children: [
                  _StandingsTab(slug: slug, season: season),
                  _MatchesTab(slug: slug, season: season, scope: MatchScope.upcoming),
                  _MatchesTab(slug: slug, season: season, scope: MatchScope.finished),
                  _ScorersTab(slug: slug, season: season),
                ],
              ),
      ),
    );
  }
}

class _StandingsTab extends ConsumerWidget {
  const _StandingsTab({required this.slug, required this.season});

  final String slug;
  final String? season;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (slug: slug, season: season);
    final value = ref.watch(standingsProvider(key));
    Future<void> refresh() async {
      try {
        await ref.read(footballDataSourceProvider).standings(slug, season: season, force: true);
      } catch (_) {}
      ref.invalidate(standingsProvider(key));
    }

    return AsyncBody<StandingsTable>(
      value: value,
      onRetry: () => ref.invalidate(standingsProvider(key)),
      loading: const SkeletonList(header: false),
      data: (table) => RefreshIndicator(
        onRefresh: refresh,
        child: table.rows.isEmpty
            ? ScrollableFill(
                child: EmptyView(
                  icon: Icons.table_rows_outlined,
                  title: season == null ? 'No table for this competition' : 'No table for $season',
                  message:
                      'Knockout cups and some seasons have no league table. Pick another season from the calendar icon.',
                ),
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(top: 8),
                children: [
                  for (final entry in table.groups.entries) ...[
                    if (table.groups.length > 1) SectionHeader(prettyLeagueName(entry.key)),
                    StandingsTableView(rows: entry.value),
                  ],
                  const _Legend(),
                  const AttributionFooter(),
                ],
              ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Text(
        'P played · W won · D drawn · L lost · GD goal difference · Pts points · Form: last five results',
        style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// League table; also used on the team page.
class StandingsTableView extends ConsumerWidget {
  const StandingsTableView({super.key, required this.rows, this.highlightSlug, this.showForm = true});

  final List<StandingRow> rows;
  final String? highlightSlug;
  final bool showForm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final favTeams = ref.watch(favoritesProvider).teamSlugs;
    final small = theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final form = showForm;
    Widget num(String text, {double w = 28, TextStyle? style}) => SizedBox(
      width: w,
      child: Text(text, textAlign: TextAlign.center, style: style ?? theme.textTheme.bodySmall),
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      // Narrow phones show P / GD / Pts / Form; wider cards add W / D / L.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final full = constraints.maxWidth >= 480;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: Row(
                  children: [
                    SizedBox(width: 26, child: Text('#', style: small)),
                    Expanded(child: Text('Team', style: small)),
                    num('P', style: small),
                    if (full) ...[num('W', style: small), num('D', style: small), num('L', style: small)],
                    num('GD', w: 34, style: small),
                    num('Pts', w: 34, style: small),
                    if (form)
                      SizedBox(
                        width: 82,
                        child: Text('Form', textAlign: TextAlign.center, style: small),
                      ),
                  ],
                ),
              ),
              const Divider(),
              for (final r in rows)
                InkWell(
                  onTap: r.team.slug.isEmpty ? null : () => context.push('/team/${r.team.slug}'),
                  child: Container(
                    color: (r.isMe || r.team.slug == highlightSlug)
                        ? theme.colorScheme.primary.withValues(alpha: 0.12)
                        : null,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        SizedBox(width: 26, child: Text('${r.position}', style: theme.textTheme.labelLarge)),
                        TeamBadge(url: r.team.crest, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            r.team.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: favTeams.contains(r.team.slug) || r.isMe ? FontWeight.w800 : FontWeight.w500,
                            ),
                          ),
                        ),
                        num('${r.played}'),
                        if (full) ...[num('${r.won}'), num('${r.drawn}'), num('${r.lost}')],
                        num(r.goalDiff > 0 ? '+${r.goalDiff}' : '${r.goalDiff}', w: 34),
                        num(
                          '${r.points}',
                          w: 34,
                          style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w900),
                        ),
                        if (form)
                          SizedBox(
                            width: 82,
                            child: Center(child: FormDots(form: r.form ?? '', size: 13)),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MatchesTab extends ConsumerWidget {
  const _MatchesTab({required this.slug, required this.season, required this.scope});

  final String slug;
  final String? season;
  final MatchScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (slug: slug, season: season, scope: scope);
    final value = ref.watch(leagueMatchesProvider(key));
    Future<void> refresh() async {
      try {
        await ref.read(footballDataSourceProvider).matches(league: slug, season: season, scope: scope, force: true);
      } catch (_) {}
      ref.invalidate(leagueMatchesProvider(key));
    }

    return AsyncBody<List<MatchSummary>>(
      value: value,
      onRetry: () => ref.invalidate(leagueMatchesProvider(key)),
      data: (matches) {
        if (matches.isEmpty) {
          return RefreshIndicator(
            onRefresh: refresh,
            child: ScrollableFill(
              child: EmptyView(
                icon: scope == MatchScope.upcoming ? Icons.event_outlined : Icons.flag_outlined,
                title: scope == MatchScope.upcoming ? 'No upcoming fixtures' : 'No results yet',
              ),
            ),
          );
        }
        // Group by day.
        final byDay = <DateTime, List<MatchSummary>>{};
        for (final m in matches) {
          byDay.putIfAbsent(Fmt.dateOnly(m.startAt ?? DateTime(2000)), () => []).add(m);
        }
        final days = byDay.keys.toList();
        return RefreshIndicator(
          onRefresh: refresh,
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: days.length + 1,
            itemBuilder: (context, i) {
              if (i == days.length) return const AttributionFooter();
              final day = days[i];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(Fmt.fullDate(day)),
                  Card(
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (var j = 0; j < byDay[day]!.length; j++) ...[
                          if (j > 0) const Divider(indent: 16, endIndent: 16),
                          MatchTile(match: byDay[day]![j]),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _ScorersTab extends ConsumerWidget {
  const _ScorersTab({required this.slug, required this.season});

  final String slug;
  final String? season;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (slug: slug, season: season);
    final value = ref.watch(leagueScorersProvider(key));
    return AsyncBody<List<TopScorer>>(
      value: value,
      onRetry: () => ref.invalidate(leagueScorersProvider(key)),
      loading: const SkeletonList(header: false),
      data: (scorers) => RefreshIndicator(
        onRefresh: () async {
          try {
            await ref.read(footballDataSourceProvider).topScorers(league: slug, season: season, force: true);
          } catch (_) {}
          ref.invalidate(leagueScorersProvider(key));
        },
        child: scorers.isEmpty
            ? const ScrollableFill(
                child: EmptyView(icon: Icons.sports_soccer_rounded, title: 'No scorers recorded'),
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  ScorerList(scorers: scorers),
                  const AttributionFooter(),
                ],
              ),
      ),
    );
  }
}

/// Ranked list of scorers (league page and global top scorers).
class ScorerList extends StatelessWidget {
  const ScorerList({super.key, required this.scorers});

  final List<TopScorer> scorers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < scorers.length; i++)
            ListTile(
              onTap: () => context.push('/player/${scorers[i].slug}'),
              leading: SizedBox(
                width: 72,
                child: Row(
                  children: [
                    SizedBox(
                      width: 26,
                      child: Text(
                        '${i + 1}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: i < 3 ? AppColors.yellowCard : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    PlayerAvatar(url: scorers[i].photo, size: 40),
                  ],
                ),
              ),
              title: Text(scorers[i].name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
              subtitle: Text(
                [
                  scorers[i].position,
                  '${scorers[i].apps} apps',
                  '${scorers[i].assists} assists',
                ].whereType<String>().join(' · '),
                style: theme.textTheme.labelSmall,
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${scorers[i].goals}',
                    style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.primary),
                  ),
                  Text('goals', style: theme.textTheme.labelSmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
