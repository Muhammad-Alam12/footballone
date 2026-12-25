import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/providers/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/live_refresher.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/updated_label.dart';
import '../../data/models/match.dart';
import '../../data/repository/football_repository.dart';
import 'matches_providers.dart';
import 'widgets/match_tile.dart';

class MatchesScreen extends ConsumerStatefulWidget {
  const MatchesScreen({super.key});

  @override
  ConsumerState<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends ConsumerState<MatchesScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final TabController _tabs = TabController(length: 3, vsync: this, initialIndex: 0);

  /// Once the user picks a tab or a day we stop choosing one for them.
  bool _userChoseTab = false;

  /// The local day the screen last treated as "today".
  DateTime _today = Fmt.dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabs.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _rollOverDay();
  }

  /// Left open overnight, the app kept showing yesterday as "today". When
  /// the day has changed and the user was on the old today, follow it.
  void _rollOverDay() {
    final now = Fmt.dateOnly(DateTime.now());
    if (now == _today) return;
    final selected = ref.read(selectedDateProvider);
    if (selected == _today) ref.read(selectedDateProvider.notifier).state = now;
    _today = now;
    if (mounted) setState(() {});
  }

  void _selectDate(DateTime date) {
    _userChoseTab = true;
    final day = Fmt.dateOnly(date);
    ref.read(selectedDateProvider.notifier).state = day;
    final today = Fmt.dateOnly(DateTime.now());
    // Pick the most useful tab for the chosen day.
    if (day.isBefore(today)) {
      _tabs.animateTo(1);
    } else if (day.isAfter(today)) {
      _tabs.animateTo(2);
    }
  }

  Future<void> _pickDate() async {
    final current = ref.read(selectedDateProvider);
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(now.year - 15),
      lastDate: DateTime(now.year + 2),
      helpText: 'Jump to date',
    );
    if (picked != null) _selectDate(picked);
  }

  void _tickLive() {
    _rollOverDay();
    ref.invalidate(liveMatchesProvider);
    final date = ref.read(selectedDateProvider);
    if (Fmt.dateOnly(DateTime.now()) == date) {
      // Kick-offs leave Upcoming and full-time results enter Finished.
      ref.invalidate(dayMatchesProvider((date: date, scope: MatchScope.upcoming)));
      ref.invalidate(dayMatchesProvider((date: date, scope: MatchScope.finished)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final date = ref.watch(selectedDateProvider);
    final liveCount = ref.watch(liveMatchesProvider).valueOrNull?.length;
    ref.listen(liveMatchesProvider, (previous, next) {
      // Nothing live on first load: open Upcoming instead of an empty tab.
      final value = next.valueOrNull;
      if (!_userChoseTab && value != null && value.isEmpty && _tabs.index == 0) {
        _userChoseTab = true;
        _tabs.animateTo(2);
      }
    });
    return LiveRefresher(
      enabled: true,
      interval: AppConfig.liveRefreshInterval,
      onTick: _tickLive,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 16,
          title: const _Logo(),
          actions: [
            IconButton(tooltip: 'Pick a date', icon: const Icon(Icons.calendar_month_rounded), onPressed: _pickDate),
            IconButton(
              tooltip: 'Search',
              icon: const Icon(Icons.search_rounded),
              onPressed: () => context.go('/search'),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(64 + 48),
            child: Column(
              children: [
                _DateStrip(selected: date, onSelected: _selectDate),
                TabBar(
                  controller: _tabs,
                  onTap: (_) => _userChoseTab = true,
                  tabAlignment: TabAlignment.fill,
                  indicatorSize: TabBarIndicatorSize.tab,
                  tabs: [
                    Tab(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const LiveDot(size: 7),
                          const SizedBox(width: 6),
                          const Text('Live'),
                          if (liveCount != null && liveCount > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(color: AppColors.live, borderRadius: BorderRadius.circular(10)),
                              child: Text(
                                '$liveCount',
                                style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Tab(text: 'Finished'),
                    const Tab(text: 'Upcoming'),
                  ],
                ),
              ],
            ),
          ),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [
            const _LiveTab(),
            _ScopeTab(date: date, scope: MatchScope.finished),
            _ScopeTab(date: date, scope: MatchScope.upcoming),
          ],
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [AppColors.green, AppColors.greenDark]),
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Icon(Icons.sports_soccer_rounded, size: 20, color: AppColors.navy900),
        ),
        const SizedBox(width: 10),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: 'Goal', style: theme.textTheme.titleLarge),
              TextSpan(
                text: 'Pulse',
                style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.primary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DateStrip extends StatefulWidget {
  const _DateStrip({required this.selected, required this.onSelected});

  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  @override
  State<_DateStrip> createState() => _DateStripState();
}

class _DateStripState extends State<_DateStrip> {
  static const _span = 7; // days before and after the centre
  static const _itemWidth = 64.0;
  final _controller = ScrollController();
  late DateTime _centre;

  @override
  void initState() {
    super.initState();
    _centre = _centreFor(widget.selected);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected(animate: false));
  }

  DateTime _centreFor(DateTime selected) {
    final today = Fmt.dateOnly(DateTime.now());
    return selected.difference(today).inDays.abs() <= _span ? today : selected;
  }

  @override
  void didUpdateWidget(covariant _DateStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      final centre = _centreFor(widget.selected);
      if (centre != _centre) setState(() => _centre = centre);
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected(animate: true));
    }
  }

  void _scrollToSelected({required bool animate}) {
    if (!_controller.hasClients) return;
    final index = widget.selected.difference(_centre).inDays + _span;
    final viewport = _controller.position.viewportDimension;
    final target = (index * _itemWidth - (viewport - _itemWidth) / 2).clamp(0.0, _controller.position.maxScrollExtent);
    if (animate) {
      _controller.animateTo(target, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    } else {
      _controller.jumpTo(target);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = [for (var i = -_span; i <= _span; i++) _centre.add(Duration(days: i))];
    return SizedBox(
      height: 64,
      child: ListView.builder(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemExtent: _itemWidth,
        itemCount: days.length,
        itemBuilder: (context, i) {
          final day = Fmt.dateOnly(days[i]);
          final selected = day == widget.selected;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
            child: Material(
              color: selected ? theme.colorScheme.primary : theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => widget.onSelected(day),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      Fmt.relativeDay(day).toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: selected ? theme.colorScheme.onPrimary : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${day.day}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: selected ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Shared list body: featured strip + league groups.
class _GroupedMatchList extends ConsumerWidget {
  const _GroupedMatchList({required this.matches, required this.onRefresh, this.header, required this.empty});

  final List<MatchSummary> matches;
  final Future<void> Function() onRefresh;
  final Widget? header;
  final Widget empty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesProvider);
    final index = ref.watch(leagueIndexProvider);
    final groups = FootballRepository.groupByLeague(
      matches,
      favoriteLeagues: favorites.leagueSlugs,
      leagueIndex: index,
    );
    final favTeams = favorites.teamSlugs;
    final top = Column(mainAxisSize: MainAxisSize.min, children: [const UpdatedLabel(), ?header]);
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: groups.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                top,
                SizedBox(height: 360, child: empty),
                const AttributionFooter(),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 8),
              itemCount: groups.length + 2,
              itemBuilder: (context, i) {
                if (i == 0) return top;
                if (i == groups.length + 1) return const AttributionFooter();
                final g = groups[i - 1];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      LeagueHeader(
                        league: g.league,
                        trailing: favorites.hasLeague(g.league.slug)
                            ? const Padding(
                                padding: EdgeInsets.only(right: 4),
                                child: Icon(Icons.star_rounded, size: 16, color: AppColors.yellowCard),
                              )
                            : null,
                      ),
                      for (var j = 0; j < g.matches.length; j++) ...[
                        if (j > 0) const Divider(indent: 16, endIndent: 16),
                        MatchTile(match: g.matches[j], highlightTeams: favTeams),
                      ],
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _LiveTab extends ConsumerWidget {
  const _LiveTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveMatchesProvider);
    Future<void> refresh() async {
      await ref.read(footballDataSourceProvider).liveMatches(force: true).catchError((_) => <MatchSummary>[]);
      ref.invalidate(liveMatchesProvider);
      await ref.read(liveMatchesProvider.future).catchError((_) => <MatchSummary>[]);
    }

    return AsyncBody(
      value: live,
      onRetry: () => ref.invalidate(liveMatchesProvider),
      data: (matches) => _GroupedMatchList(
        matches: matches,
        onRefresh: refresh,
        header: const _FeaturedStrip(),
        empty: const EmptyView(
          icon: Icons.sports_soccer_rounded,
          title: 'No matches in play right now',
          message: 'Live scores update every 30 seconds. Check Upcoming for the next kick-offs.',
        ),
      ),
    );
  }
}

class _ScopeTab extends ConsumerWidget {
  const _ScopeTab({required this.date, required this.scope});

  final DateTime date;
  final MatchScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (date: date, scope: scope);
    final value = ref.watch(dayMatchesProvider(key));
    Future<void> refresh() async {
      // Pull-to-refresh skips the cache for the whole day, extra pages included.
      try {
        await ref.read(repositoryProvider).dayMatches(date, scope, force: true).drain<void>();
      } catch (_) {}
      ref.invalidate(dayMatchesProvider(key));
      await ref.read(dayMatchesProvider(key).future).catchError((_) => <MatchSummary>[]);
    }

    final isToday = Fmt.dateOnly(DateTime.now()) == date;
    return AsyncBody(
      value: value,
      onRetry: () => ref.invalidate(dayMatchesProvider(key)),
      data: (matches) => _GroupedMatchList(
        matches: matches,
        onRefresh: refresh,
        header: scope == MatchScope.upcoming && isToday ? const _FeaturedStrip() : null,
        empty: EmptyView(
          icon: scope == MatchScope.finished ? Icons.flag_outlined : Icons.event_outlined,
          title: scope == MatchScope.finished
              ? 'No results for ${Fmt.fullDate(date)}'
              : 'No fixtures for ${Fmt.fullDate(date)}',
          message: 'Try another day from the strip above or the calendar.',
        ),
      ),
    );
  }
}

/// Featured fixtures carousel shown at the top of Live / today's Upcoming.
class _FeaturedStrip extends ConsumerWidget {
  const _FeaturedStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final featured = ref.watch(featuredMatchesProvider).valueOrNull ?? const <MatchSummary>[];
    if (featured.isEmpty) return const SizedBox(height: 4);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Featured', padding: EdgeInsets.fromLTRB(16, 12, 16, 8)),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: featured.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) => _FeaturedCard(match: featured[i]),
          ),
        ),
      ],
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({required this.match});

  final MatchSummary match;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = match;
    final width = MediaQuery.sizeOf(context).width * 0.78;
    return SizedBox(
      width: width.clamp(240, 360),
      child: Material(
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [theme.colorScheme.primary.withValues(alpha: 0.28), theme.colorScheme.surfaceContainerHigh],
            ),
          ),
          child: InkWell(
            onTap: () => context.push('/match/${m.mid}'),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      NetImage(url: m.league?.badge, size: 18, fallbackIcon: Icons.emoji_events_outlined),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          m.league?.displayName ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium,
                        ),
                      ),
                      if (m.isLive)
                        Text(
                          m.liveLabel,
                          style: const TextStyle(color: AppColors.live, fontWeight: FontWeight.w900),
                        )
                      else
                        Text(
                          '${Fmt.relativeDay(m.startAt ?? DateTime.now())} ${Fmt.time(m.startAt)}',
                          style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: _FeaturedTeam(name: m.home.displayName, badge: m.home.crest),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          m.hasScore ? '${m.home.score} - ${m.away.score}' : 'vs',
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                      Expanded(
                        child: _FeaturedTeam(name: m.away.displayName, badge: m.away.crest),
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (m.venue?.name != null)
                    Text(
                      m.venue!.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeaturedTeam extends StatelessWidget {
  const _FeaturedTeam({required this.name, this.badge});

  final String name;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TeamBadge(url: badge, size: 36),
        const SizedBox(height: 6),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ],
    );
  }
}
