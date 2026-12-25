import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/league.dart';
import '../../data/repository/football_repository.dart';

class LeaguesScreen extends ConsumerStatefulWidget {
  const LeaguesScreen({super.key});

  @override
  ConsumerState<LeaguesScreen> createState() => _LeaguesScreenState();
}

class _LeaguesScreenState extends ConsumerState<LeaguesScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      await ref.read(footballDataSourceProvider).leagues(force: true);
    } catch (_) {}
    ref.invalidate(leaguesProvider);
    try {
      await ref.read(leaguesProvider.future);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final leagues = ref.watch(leaguesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Leagues'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search competitions or countries',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setState(() {
                          _search.clear();
                          _query = '';
                        }),
                      ),
              ),
            ),
          ),
        ),
      ),
      body: AsyncBody<List<LeagueSummary>>(
        value: leagues,
        onRetry: () => ref.invalidate(leaguesProvider),
        loading: const SkeletonLeagueList(),
        data: (all) => RefreshIndicator(
          onRefresh: _refresh,
          child: _query.trim().isEmpty
              ? _Browse(leagues: all)
              : _Results(leagues: FootballRepository.filterLeagues(all, _query)),
        ),
      ),
    );
  }
}

class SkeletonLeagueList extends StatelessWidget {
  const SkeletonLeagueList({super.key});

  @override
  Widget build(BuildContext context) => const SkeletonListLike();
}

/// Reuses the generic skeleton without match headers.
class SkeletonListLike extends StatelessWidget {
  const SkeletonListLike({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var i = 0; i < 10; i++)
          const ListTile(
            leading: _Box(28),
            title: Align(alignment: Alignment.centerLeft, child: _Box(140, h: 14)),
          ),
      ],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box(this.w, {this.h});

  final double w;
  final double? h;

  @override
  Widget build(BuildContext context) => Container(
    width: w,
    height: h ?? w,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(6),
    ),
  );
}

class _Results extends StatelessWidget {
  const _Results({required this.leagues});

  final List<LeagueSummary> leagues;

  @override
  Widget build(BuildContext context) {
    if (leagues.isEmpty) {
      return const ScrollableFill(
        child: EmptyView(icon: Icons.search_off_rounded, title: 'No competitions match your search'),
      );
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: leagues.length,
      itemBuilder: (context, i) => LeagueListTile(league: leagues[i], showCountry: true),
    );
  }
}

class _Browse extends ConsumerWidget {
  const _Browse({required this.leagues});

  final List<LeagueSummary> leagues;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesProvider);
    final bySlug = {for (final l in leagues) l.slug: l};
    final popular = popularLeagueSlugs.map((s) => bySlug[s]).whereType<LeagueSummary>().toList();
    final byCountry = <String, List<LeagueSummary>>{};
    for (final l in leagues) {
      byCountry.putIfAbsent(l.countryLabel, () => []).add(l);
    }
    final countries = byCountry.keys.toList()
      ..sort((a, b) {
        if (a == 'International') return -1;
        if (b == 'International') return 1;
        return a.compareTo(b);
      });
    final theme = Theme.of(context);
    final head = <Widget>[
      if (favorites.leagues.isNotEmpty) ...[
        const SectionHeader('Your leagues'),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final f in favorites.leagues)
                LeagueListTile(
                  league:
                      bySlug[f.slug] ??
                      LeagueSummary(slug: f.slug, name: f.name, country: f.country, badge: f.badge, flag: f.flag),
                  showCountry: true,
                ),
            ],
          ),
        ),
      ],
      const SectionHeader('Popular'),
      SizedBox(
        height: 112,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: popular.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, i) => _PopularCard(league: popular[i]),
        ),
      ),
      SectionHeader('All competitions · ${leagues.length}'),
    ];
    // Built lazily: there are 250+ countries.
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: head.length + countries.length + 1,
      itemBuilder: (context, i) {
        if (i < head.length) return head[i];
        if (i == head.length + countries.length) return const AttributionFooter();
        final country = countries[i - head.length];
        final list = byCountry[country]!;
        return ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          leading: country == 'International'
              ? const Icon(Icons.public_rounded)
              : FlagImage(url: list.first.flag, width: 24),
          title: Text(country, style: theme.textTheme.titleSmall),
          subtitle: Text('${list.length} competitions', style: theme.textTheme.labelSmall),
          children: [for (final l in list) LeagueListTile(league: l)],
        );
      },
    );
  }
}

class _PopularCard extends StatelessWidget {
  const _PopularCard({required this.league});

  final LeagueSummary league;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 96,
      child: Material(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/league/${league.slug}'),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                NetImage(url: league.badge ?? league.flag, size: 40, fallbackIcon: Icons.emoji_events_outlined),
                const SizedBox(height: 8),
                Text(
                  league.displayName,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LeagueListTile extends ConsumerWidget {
  const LeagueListTile({super.key, required this.league, this.showCountry = false});

  final LeagueSummary league;
  final bool showCountry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFav = ref.watch(favoritesProvider.select((f) => f.hasLeague(league.slug)));
    return ListTile(
      onTap: () => context.push('/league/${league.slug}'),
      leading: NetImage(url: league.badge ?? league.flag, size: 28, fallbackIcon: Icons.emoji_events_outlined),
      title: Text(league.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: showCountry ? Text(league.countryLabel) : null,
      trailing: IconButton(
        tooltip: isFav ? 'Unfollow' : 'Follow',
        icon: Icon(isFav ? Icons.star_rounded : Icons.star_outline_rounded, color: isFav ? AppColors.yellowCard : null),
        onPressed: () => ref.read(favoritesProvider.notifier).toggleLeague(league.toRef()),
      ),
    );
  }
}
