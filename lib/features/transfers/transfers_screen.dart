import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/transfer.dart';
import '../search/search_screen.dart';

final transferSeasonsProvider = FutureProvider.autoDispose<List<TransferSeason>>(
  (ref) => ref.watch(footballDataSourceProvider).transferSeasons(),
);

final topTransfersProvider = FutureProvider.autoDispose.family<List<Transfer>, String?>(
  (ref, season) => ref.watch(footballDataSourceProvider).topTransfers(season: season),
);

class TransfersScreen extends ConsumerStatefulWidget {
  const TransfersScreen({super.key});

  @override
  ConsumerState<TransfersScreen> createState() => _TransfersScreenState();
}

class _TransfersScreenState extends ConsumerState<TransfersScreen> {
  String? _season; // null = all-time

  @override
  Widget build(BuildContext context) {
    final seasons = ref.watch(transferSeasonsProvider).valueOrNull ?? const <TransferSeason>[];
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Transfers'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Top transfers'),
              Tab(text: 'Most valuable'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            Column(
              children: [
                SizedBox(
                  height: 52,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: const Text('All-time'),
                          selected: _season == null,
                          onSelected: (_) => setState(() => _season = null),
                        ),
                      ),
                      for (final s in seasons)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(s.label),
                            selected: _season == s.label,
                            onSelected: (_) => setState(() => _season = s.label),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(child: _TransferList(season: _season)),
              ],
            ),
            const _ValuableList(),
          ],
        ),
      ),
    );
  }
}

class _TransferList extends ConsumerWidget {
  const _TransferList({required this.season});

  final String? season;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(topTransfersProvider(season));
    final theme = Theme.of(context);
    return AsyncBody<List<Transfer>>(
      value: value,
      onRetry: () => ref.invalidate(topTransfersProvider(season)),
      data: (list) => RefreshIndicator(
        onRefresh: () async {
          try {
            await ref.read(footballDataSourceProvider).topTransfers(season: season, force: true);
          } catch (_) {}
          ref.invalidate(topTransfersProvider(season));
        },
        child: list.isEmpty
            ? const ScrollableFill(
                child: EmptyView(icon: Icons.swap_horiz_rounded, title: 'No transfers recorded'),
              )
            : ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: list.length + 1,
                itemBuilder: (context, i) {
                  if (i == list.length) return const AttributionFooter();
                  final t = list[i];
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => context.push('/player/${t.playerSlug}'),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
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
                            PlayerAvatar(url: t.photo, size: 48),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(t.playerName, style: theme.textTheme.titleSmall),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Flexible(
                                        child: _ClubLink(name: t.from, slug: t.fromSlug),
                                      ),
                                      const Padding(
                                        padding: EdgeInsets.symmetric(horizontal: 4),
                                        child: Icon(Icons.arrow_forward_rounded, size: 14),
                                      ),
                                      Flexible(
                                        child: _ClubLink(name: t.to, slug: t.toSlug),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    Fmt.shortDate(t.date),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              Fmt.money(t.feeEur),
                              style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.primary),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _ClubLink extends StatelessWidget {
  const _ClubLink({required this.name, required this.slug});

  final String? name;
  final String? slug;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: slug == null ? null : () => context.push('/team/$slug'),
      child: Text(
        shortTeamName(name ?? '?'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ValuableList extends ConsumerWidget {
  const _ValuableList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(valuablePlayersProvider);
    final theme = Theme.of(context);
    return AsyncBody<List<ValuedPlayer>>(
      value: value,
      onRetry: () => ref.invalidate(valuablePlayersProvider),
      data: (list) => ListView.builder(
        itemCount: list.length + 1,
        itemBuilder: (context, i) {
          if (i == list.length) return const AttributionFooter();
          final p = list[i];
          return ListTile(
            onTap: () => context.push('/player/${p.slug}'),
            leading: SizedBox(
              width: 70,
              child: Row(
                children: [
                  SizedBox(width: 26, child: Text('${i + 1}', style: theme.textTheme.titleSmall)),
                  PlayerAvatar(url: p.photo, size: 40),
                ],
              ),
            ),
            title: Text(p.name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
            subtitle: Text(
              [p.position, if (p.asOf != null) 'as of ${Fmt.shortDate(p.asOf)}'].whereType<String>().join(' · '),
            ),
            trailing: Text(
              Fmt.money(p.marketValueEur),
              style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary),
            ),
          );
        },
      ),
    );
  }
}
