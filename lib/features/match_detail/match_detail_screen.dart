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
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/match.dart';
import '../../data/models/match_detail.dart';
import 'tabs/h2h_tab.dart';
import 'tabs/injuries_tab.dart';
import 'tabs/lineups_tab.dart';
import 'tabs/prediction_tab.dart';
import 'tabs/stats_tab.dart';
import 'tabs/summary_tab.dart';

final matchDetailProvider = FutureProvider.autoDispose.family<MatchDetail, int>(
  (ref, mid) => ref.watch(footballDataSourceProvider).matchDetail(mid),
);

/// Pull-to-refresh for any tab of the match page.
Future<void> refreshMatch(WidgetRef ref, int mid) async {
  try {
    await ref.read(footballDataSourceProvider).matchDetail(mid, force: true);
  } catch (_) {}
  ref.invalidate(matchDetailProvider(mid));
  try {
    await ref.read(matchDetailProvider(mid).future);
  } catch (_) {}
}

class MatchDetailScreen extends ConsumerWidget {
  const MatchDetailScreen({super.key, required this.mid});

  final int mid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(matchDetailProvider(mid));
    final detail = value.valueOrNull;
    return LiveRefresher(
      enabled: detail?.match.isLive ?? false,
      interval: AppConfig.liveRefreshInterval,
      onTick: () => ref.invalidate(matchDetailProvider(mid)),
      child: Scaffold(
        body: value.when(
          skipLoadingOnRefresh: true,
          skipLoadingOnReload: true,
          loading: () => Scaffold(appBar: AppBar(), body: const SkeletonDetail()),
          error: (e, _) => Scaffold(
            appBar: AppBar(),
            body: ErrorView(error: e, onRetry: () => ref.invalidate(matchDetailProvider(mid))),
          ),
          data: (d) => _MatchBody(detail: d),
        ),
      ),
    );
  }
}

class _MatchBody extends StatelessWidget {
  const _MatchBody({required this.detail});

  final MatchDetail detail;

  static const _tabs = ['Summary', 'Lineups', 'Stats', 'H2H & Form', 'Prediction', 'Injuries'];

  @override
  Widget build(BuildContext context) {
    final m = detail.match;
    final theme = Theme.of(context);
    return DefaultTabController(
      length: _tabs.length,
      child: NestedScrollView(
        headerSliverBuilder: (context, innerScrolled) => [
          SliverOverlapAbsorber(
            handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
            sliver: SliverAppBar(
              pinned: true,
              expandedHeight: 320,
              forceElevated: innerScrolled,
              backgroundColor: theme.colorScheme.surfaceContainerLowest,
              title: innerScrolled
                  ? Text(
                      '${m.home.displayName} ${m.home.score ?? ''} - ${m.away.score ?? ''} ${m.away.displayName}',
                      style: theme.textTheme.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    )
                  : null,
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.pin,
                background: _Header(detail: detail),
              ),
              bottom: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [for (final t in _tabs) Tab(text: t)],
              ),
            ),
          ),
        ],
        body: TabBarView(
          children: [
            _TabScroll(
              name: 'summary',
              child: SummaryTab(detail: detail),
            ),
            _TabScroll(
              name: 'lineups',
              child: LineupsTab(detail: detail),
            ),
            _TabScroll(
              name: 'stats',
              child: StatsTab(detail: detail),
            ),
            _TabScroll(
              name: 'h2h',
              child: H2HTab(detail: detail),
            ),
            _TabScroll(
              name: 'prediction',
              child: PredictionTab(detail: detail),
            ),
            _TabScroll(
              name: 'injuries',
              child: InjuriesTab(detail: detail),
            ),
          ],
        ),
      ),
    );
  }
}

/// Each tab: overlap injector + its slivers + attribution footer, with
/// pull-to-refresh.
class _TabScroll extends ConsumerWidget {
  const _TabScroll({required this.name, required this.child});

  final String name;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mid = context.findAncestorWidgetOfExactType<MatchDetailScreen>()!.mid;
    return SafeArea(
      top: false,
      bottom: false,
      child: Builder(
        builder: (context) => RefreshIndicator(
          edgeOffset: 120,
          notificationPredicate: (n) => n.depth == 0,
          onRefresh: () => refreshMatch(ref, mid),
          child: CustomScrollView(
            key: PageStorageKey(name),
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverOverlapInjector(handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context)),
              SliverToBoxAdapter(child: child),
              const SliverToBoxAdapter(child: AttributionFooter()),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.detail});

  final MatchDetail detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = detail.match;
    final topPad = MediaQuery.paddingOf(context).top;

    Widget centre;
    if (m.hasScore && !m.isUpcoming) {
      centre = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${m.home.score}  -  ${m.away.score}',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 36,
              color: m.isLive ? AppColors.live : theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          _StatusPill(match: m),
          if (detail.halfTime != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'HT ${detail.halfTime}${detail.penalties != null ? '  ·  Pens ${detail.penalties}' : ''}',
                style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
        ],
      );
    } else {
      centre = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(Fmt.time(m.startAt), style: theme.textTheme.headlineMedium),
          const SizedBox(height: 4),
          Text(
            m.startAt == null ? '' : '${Fmt.relativeDay(m.startAt!)} · ${Fmt.dayMonth(m.startAt)}',
            style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          if (m.phase != MatchPhase.upcoming) ...[const SizedBox(height: 6), _StatusPill(match: m)],
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [theme.colorScheme.primary.withValues(alpha: 0.20), theme.colorScheme.surfaceContainerLowest],
        ),
      ),
      padding: EdgeInsets.fromLTRB(16, topPad + 52, 16, 56),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: m.league == null ? null : () => context.push('/league/${m.league!.slug}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (m.league?.flag != null) ...[FlagImage(url: m.league!.flag, width: 16), const SizedBox(width: 6)],
                  Flexible(
                    child: Text(
                      [m.league?.displayName, m.round].whereType<String>().join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            // Scales down instead of overflowing with large system fonts.
            child: LayoutBuilder(
              builder: (context, c) => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: c.maxWidth,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _HeaderTeam(team: m.home)),
                      Padding(padding: const EdgeInsets.only(top: 8), child: centre),
                      Expanded(child: _HeaderTeam(team: m.away)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 4,
            children: [
              if (m.venue != null && !m.venue!.isEmpty) _Meta(icon: Icons.stadium_outlined, text: m.venue!.label),
              if (detail.referee != null) _Meta(icon: Icons.sports_outlined, text: detail.referee!),
            ],
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.match});

  final MatchSummary match;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final live = match.isLive;
    final color = live ? AppColors.live : theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (live) ...[const LiveDot(size: 7), const SizedBox(width: 6)],
          Text(
            live ? (match.status == 'HT' ? 'Half-time' : match.liveLabel) : statusLabel(match.status),
            style: theme.textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _HeaderTeam extends StatelessWidget {
  const _HeaderTeam({required this.team});

  final TeamSide team;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ctx = team.context;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: team.slug.isEmpty ? null : () => context.push('/team/${team.slug}'),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          children: [
            Hero(
              tag: 'badge-${team.slug}',
              child: TeamBadge(url: team.crest, size: 52),
            ),
            const SizedBox(height: 8),
            Text(
              team.displayName,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall,
            ),
            if (ctx?.position != null)
              Text(
                '${_ordinal(ctx!.position!)} · ${ctx.points ?? 0} pts',
                style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
          ],
        ),
      ),
    );
  }

  static String _ordinal(int n) {
    if (n % 100 >= 11 && n % 100 <= 13) return '${n}th';
    return switch (n % 10) {
      1 => '${n}st',
      2 => '${n}nd',
      3 => '${n}rd',
      _ => '${n}th',
    };
  }
}
