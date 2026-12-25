import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/common.dart';
import '../../data/models/search.dart';
import '../../data/models/transfer.dart';
import '../leagues/leagues_screen.dart';

final searchQueryProvider = StateProvider<String>((ref) => '');

/// Debounced search: waits 400 ms after the last keystroke and is cancelled
/// (auto-disposed) when the query changes again.
final searchResultsProvider = FutureProvider.autoDispose<SearchResults>((ref) async {
  final query = ref.watch(searchQueryProvider).trim();
  if (query.length < 2) return const SearchResults();
  var cancelled = false;
  ref.onDispose(() => cancelled = true);
  await Future<void>.delayed(const Duration(milliseconds: 400));
  if (cancelled) throw StateError('cancelled');
  return ref.read(repositoryProvider).search(query);
});

final valuablePlayersProvider = FutureProvider.autoDispose<List<ValuedPlayer>>(
  (ref) => ref.watch(footballDataSourceProvider).mostValuablePlayers(),
);

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _controller = TextEditingController(text: ref.read(searchQueryProvider));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Search'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onChanged: (v) => ref.read(searchQueryProvider.notifier).state = v,
              decoration: InputDecoration(
                hintText: 'Teams, players, competitions',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _controller.clear();
                          ref.read(searchQueryProvider.notifier).state = '';
                        },
                      ),
              ),
            ),
          ),
        ),
      ),
      body: query.trim().length < 2 ? const _Suggestions() : const _Results(),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(searchResultsProvider);
    final theme = Theme.of(context);
    return AsyncBody<SearchResults>(
      value: results,
      onRetry: () => ref.invalidate(searchResultsProvider),
      loading: const Center(child: CircularProgressIndicator()),
      data: (r) {
        if (r.isEmpty) {
          return const EmptyView(
            icon: Icons.search_off_rounded,
            title: 'No results',
            message: 'Try a club name ("Arsenal"), a player ("Messi") or a competition ("LaLiga").',
          );
        }
        return ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            if (r.teams.isNotEmpty) ...[
              SectionHeader('Teams · ${r.teams.length}'),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final t in r.teams.take(25))
                      ListTile(
                        onTap: () => context.push('/team/${t.slug}'),
                        leading: TeamBadge(url: t.crest, size: 30),
                        title: Text(t.displayName),
                        subtitle: t.displayName != t.name
                            ? Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis)
                            : null,
                        trailing: _TeamStar(team: t),
                      ),
                  ],
                ),
              ),
            ],
            if (r.players.isNotEmpty) ...[
              SectionHeader('Players · ${r.players.length}'),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final p in r.players.take(25))
                      ListTile(
                        onTap: () => context.push('/player/${p.slug}'),
                        leading: PlayerAvatar(url: p.photo, size: 36),
                        title: Text(p.name),
                        subtitle: p.position == null ? null : Text(p.position!),
                        trailing: const Icon(Icons.chevron_right_rounded),
                      ),
                  ],
                ),
              ),
            ],
            if (r.leagues.isNotEmpty) ...[
              SectionHeader('Competitions · ${r.leagues.length}'),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(children: [for (final l in r.leagues) LeagueListTile(league: l, showCountry: true)]),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Text(
                'Player search covers players indexed by the data source; browse a team squad to find others.',
                style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            const AttributionFooter(),
          ],
        );
      },
    );
  }
}

class _TeamStar extends ConsumerWidget {
  const _TeamStar({required this.team});

  final TeamRef team;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFav = ref.watch(favoritesProvider.select((f) => f.hasTeam(team.slug)));
    return IconButton(
      icon: Icon(isFav ? Icons.star_rounded : Icons.star_outline_rounded, color: isFav ? AppColors.yellowCard : null),
      onPressed: () => ref.read(favoritesProvider.notifier).toggleTeam(team),
    );
  }
}

class _Suggestions extends ConsumerWidget {
  const _Suggestions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final players = ref.watch(valuablePlayersProvider).valueOrNull ?? const <ValuedPlayer>[];
    final theme = Theme.of(context);
    const quick = ['Real Madrid', 'Arsenal', 'Barcelona', 'Bayern', 'Inter', 'Messi', 'Haaland', 'Premier League'];
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        const SectionHeader('Try'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final q in quick)
                ActionChip(
                  label: Text(q),
                  onPressed: () {
                    ref.read(searchQueryProvider.notifier).state = q;
                    final state = context.findAncestorStateOfType<_SearchScreenState>();
                    state?._controller.text = q;
                  },
                ),
            ],
          ),
        ),
        if (players.isNotEmpty) ...[
          const SectionHeader('Most valuable players'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final p in players.take(15))
                  ListTile(
                    onTap: () => context.push('/player/${p.slug}'),
                    leading: PlayerAvatar(url: p.photo, size: 36),
                    title: Text(p.name),
                    subtitle: p.position == null ? null : Text(p.position!),
                    trailing: Text(
                      Fmt.money(p.marketValueEur),
                      style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary),
                    ),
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
