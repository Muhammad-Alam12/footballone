import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/providers/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/live_refresher.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/match.dart';
import '../../data/repository/football_repository.dart';
import '../matches/widgets/match_tile.dart';

final favoritesFeedProvider = FutureProvider.autoDispose<FavoritesFeed>((ref) {
  final favorites = ref.watch(favoritesProvider);
  return ref.watch(repositoryProvider).favoritesFeed(favorites);
});

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesProvider);
    final feed = ref.watch(favoritesFeedProvider);
    final theme = Theme.of(context);

    if (favorites.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Favourites')),
        body: EmptyView(
          icon: Icons.star_outline_rounded,
          title: 'Follow your teams and leagues',
          message:
              'Tap the star on any team or competition. Their live games, next fixtures and '
              'latest results will be collected here.',
          action: Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => context.go('/leagues'),
                icon: const Icon(Icons.emoji_events_outlined),
                label: const Text('Browse leagues'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.go('/search'),
                icon: const Icon(Icons.search_rounded),
                label: const Text('Find a team'),
              ),
            ],
          ),
        ),
      );
    }

    Future<void> refresh() async {
      try {
        await ref.read(repositoryProvider).favoritesFeed(favorites, force: true);
      } catch (_) {}
      ref.invalidate(favoritesFeedProvider);
    }

    final hasLive = (feed.valueOrNull?.live.isNotEmpty ?? false);
    return LiveRefresher(
      enabled: hasLive,
      interval: AppConfig.liveRefreshInterval,
      onTick: () => ref.invalidate(favoritesFeedProvider),
      child: Scaffold(
        appBar: AppBar(title: const Text('Favourites')),
        body: RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (favorites.teams.isNotEmpty) ...[
                const SectionHeader('Teams'),
                SizedBox(
                  height: 100,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: favorites.teams.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final t = favorites.teams[i];
                      return _Chip(
                        image: TeamBadge(url: t.crest, size: 36),
                        label: t.displayName,
                        onTap: () => context.push('/team/${t.slug}'),
                        onRemove: () => ref.read(favoritesProvider.notifier).toggleTeam(t),
                      );
                    },
                  ),
                ),
              ],
              if (favorites.leagues.isNotEmpty) ...[
                const SectionHeader('Leagues'),
                SizedBox(
                  height: 100,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: favorites.leagues.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final l = favorites.leagues[i];
                      return _Chip(
                        image: NetImage(url: l.badge ?? l.flag, size: 36, fallbackIcon: Icons.emoji_events_outlined),
                        label: l.toRef().displayName,
                        onTap: () => context.push('/league/${l.slug}'),
                        onRemove: () => ref.read(favoritesProvider.notifier).toggleLeague(l.toRef()),
                      );
                    },
                  ),
                ),
              ],
              ...feed.when(
                skipLoadingOnRefresh: true,
                skipLoadingOnReload: true,
                loading: () => [
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  Center(
                    child: Text(
                      'Collecting fixtures for your favourites…',
                      style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                ],
                error: (e, _) => [
                  ErrorView(error: e, onRetry: () => ref.invalidate(favoritesFeedProvider), compact: true),
                ],
                data: (f) => [
                  if (f.isEmpty)
                    const SizedBox(
                      height: 260,
                      child: EmptyView(icon: Icons.event_busy_rounded, title: 'No fixtures found for your favourites'),
                    ),
                  if (f.live.isNotEmpty) ...[
                    const SectionHeader('Live now', trailing: LiveDot()),
                    _MatchCard(matches: f.live, highlight: favorites.teamSlugs),
                  ],
                  if (f.upcoming.isNotEmpty) ...[
                    const SectionHeader('Next up'),
                    _MatchCard(matches: f.upcoming, highlight: favorites.teamSlugs),
                  ],
                  if (f.results.isNotEmpty) ...[
                    const SectionHeader('Latest results'),
                    _MatchCard(matches: f.results, highlight: favorites.teamSlugs),
                  ],
                ],
              ),
              const AttributionFooter(),
            ],
          ),
        ),
      ),
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.matches, required this.highlight});

  final List<MatchSummary> matches;
  final Set<String> highlight;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < matches.length; i++) ...[
            if (i > 0) const Divider(indent: 16, endIndent: 16),
            MatchTile(match: matches[i], showDate: !matches[i].isLive, showLeague: true, highlightTeams: highlight),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.image, required this.label, required this.onTap, required this.onRemove});

  final Widget image;
  final String label;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 92,
      child: Material(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          onLongPress: onRemove,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    image,
                    const SizedBox(height: 6),
                    Text(
                      label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              const Positioned(
                top: 4,
                right: 4,
                child: Icon(Icons.star_rounded, size: 14, color: AppColors.yellowCard),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
