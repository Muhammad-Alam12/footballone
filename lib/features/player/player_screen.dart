import 'dart:math' as math;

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
import '../../data/models/player.dart';

final playerProfileProvider = FutureProvider.autoDispose.family<PlayerProfile, String>(
  (ref, slug) => ref.watch(footballDataSourceProvider).playerProfile(slug),
);

final playerInfoProvider = FutureProvider.autoDispose.family<PlayerInfo?, String>((ref, slug) async {
  try {
    return await ref.watch(footballDataSourceProvider).player(slug);
  } catch (_) {
    return null;
  }
});

class PlayerScreen extends ConsumerWidget {
  const PlayerScreen({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(playerProfileProvider(slug));
    final info = ref.watch(playerInfoProvider(slug)).valueOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(value.valueOrNull?.name ?? '')),
      body: value.when(
        skipLoadingOnRefresh: true,
        loading: () => const SkeletonDetail(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(playerProfileProvider(slug))),
        data: (p) => RefreshIndicator(
          onRefresh: () async {
            try {
              await ref.read(footballDataSourceProvider).playerProfile(slug, force: true);
            } catch (_) {}
            ref.invalidate(playerProfileProvider(slug));
          },
          child: _PlayerBody(profile: p, info: info),
        ),
      ),
    );
  }
}

class _PlayerBody extends StatelessWidget {
  const _PlayerBody({required this.profile, required this.info});

  final PlayerProfile profile;
  final PlayerInfo? info;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final theme = Theme.of(context);
    final age = info?.age ?? Fmt.ageFrom(p.dob);
    final club = p.currentClub;
    final careerTiles = <(String, String)>[
      if (p.career?.apps != null) ('Apps', '${p.career!.apps}'),
      if (p.career?.goals != null) ('Goals', '${p.career!.goals}'),
      if (p.career?.assists != null) ('Assists', '${p.career!.assists}'),
      if (p.career?.minutes != null) ('Minutes', '${p.career!.minutes}'),
    ];
    final statTiles = <(String, String)>[
      for (final e in _statLabels.entries)
        if (p.stats[e.key] != null) (e.value, _fmtStat(e.key, p.stats[e.key]!)),
    ];
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        // Header
        Container(
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [theme.colorScheme.primary.withValues(alpha: 0.25), theme.colorScheme.surfaceContainer],
            ),
          ),
          child: Row(
            children: [
              PlayerAvatar(url: p.photo ?? info?.photo, size: 92),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: theme.textTheme.titleLarge),
                    if (p.fullName != null && p.fullName != p.name)
                      Text(
                        p.fullName!,
                        style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    const SizedBox(height: 6),
                    if (p.position != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          p.position!,
                          style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.primary),
                        ),
                      ),
                    const SizedBox(height: 8),
                    if (club != null || info?.currentTeamName != null)
                      InkWell(
                        onTap: club == null || club.slug.isEmpty ? null : () => context.push('/team/${club.slug}'),
                        child: Row(
                          children: [
                            TeamBadge(url: club?.crest ?? info?.currentTeamBadge, size: 20),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                club?.displayName ?? shortTeamName(info!.currentTeamName!),
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelLarge,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SectionHeader('Profile'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              runSpacing: 14,
              children: [
                for (final t in [
                  if (age != null)
                    InfoTile(
                      icon: Icons.cake_outlined,
                      label: 'Age',
                      value: '$age${p.dob != null ? ' (${Fmt.shortDate(p.dob)})' : ''}',
                    ),
                  if (p.nationality != null)
                    InfoTile(icon: Icons.flag_outlined, label: 'Nationality', value: p.nationality!),
                  if (p.heightCm != null)
                    InfoTile(icon: Icons.height_rounded, label: 'Height', value: '${p.heightCm} cm'),
                  if (info?.weightKg != null)
                    InfoTile(icon: Icons.monitor_weight_outlined, label: 'Weight', value: '${info!.weightKg} kg'),
                  if (p.foot != null)
                    InfoTile(icon: Icons.directions_walk_rounded, label: 'Preferred foot', value: _cap(p.foot!)),
                  if (info?.placeOfBirth != null)
                    InfoTile(icon: Icons.place_outlined, label: 'Born in', value: info!.placeOfBirth!),
                  if (info?.jerseyNumber != null)
                    InfoTile(icon: Icons.tag_rounded, label: 'Shirt', value: '#${info!.jerseyNumber}'),
                ])
                  FractionallySizedBox(
                    widthFactor: 0.5,
                    child: Padding(padding: const EdgeInsets.only(right: 8), child: t),
                  ),
              ],
            ),
          ),
        ),
        if (p.marketValueEur != null) ...[
          const SectionHeader('Market value'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.trending_up_rounded, color: AppColors.green),
              title: Text(
                Fmt.money(p.marketValueEur),
                style: theme.textTheme.headlineSmall?.copyWith(color: theme.colorScheme.primary),
              ),
              subtitle: const Text('Estimated market value'),
            ),
          ),
        ],
        if (careerTiles.isNotEmpty) ...[const SectionHeader('Career totals'), _NumberGrid(items: careerTiles)],
        if (p.seasons.isNotEmpty) ...[
          const SectionHeader('Latest season'),
          Card(
            child: Column(
              children: [
                for (final s in p.seasons)
                  ListTile(
                    dense: true,
                    leading: TeamBadge(url: s.club?.crest, size: 26),
                    title: Text(
                      s.competition,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text('${s.appearances ?? 0} apps · ${s.goals ?? 0} goals · ${s.assists ?? 0} assists'),
                    trailing: RatingChip(rating: s.rating),
                  ),
              ],
            ),
          ),
        ],
        if (p.radar.length >= 3) ...[
          const SectionHeader('Player profile radar'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: AspectRatio(
                aspectRatio: 1.25,
                child: RadarChart(axes: p.radar, color: theme.colorScheme.primary),
              ),
            ),
          ),
        ],
        if (statTiles.isNotEmpty) ...[const SectionHeader('Per 90 & accuracy'), _NumberGrid(items: statTiles)],
        if (p.form.isNotEmpty) ...[
          const SectionHeader('Recent matches'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final f in p.form.take(10))
                  ListTile(
                    dense: true,
                    onTap: f.mid == 0 ? null : () => context.push('/match/${f.mid}'),
                    leading: TeamBadge(url: (f.isHome ? f.away : f.home).crest, size: 26),
                    title: Text(
                      '${f.home.displayName} ${f.home.score ?? ''}–${f.away.score ?? ''} ${f.away.displayName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      [
                        Fmt.shortDate(f.date),
                        if (f.minutes != null) "${f.minutes}'",
                        if (f.goals > 0) '${f.goals} G',
                        if (f.assists > 0) '${f.assists} A',
                      ].join(' · '),
                    ),
                    trailing: RatingChip(rating: f.rating),
                  ),
              ],
            ),
          ),
        ],
        if (p.transfers.isNotEmpty) ...[
          const SectionHeader('Transfers'),
          Card(
            child: Column(children: [for (final t in p.transfers) _TransferRow(transfer: t)]),
          ),
        ],
        if (p.trophies.isNotEmpty) ...[
          SectionHeader('Trophies · ${p.trophies.where((t) => t.isWinner).length} won'),
          Card(
            child: Column(
              children: [
                for (final t in p.trophies.take(20))
                  ListTile(
                    dense: true,
                    leading: Icon(
                      t.isWinner ? Icons.emoji_events_rounded : Icons.military_tech_outlined,
                      color: t.isWinner ? AppColors.yellowCard : theme.colorScheme.onSurfaceVariant,
                    ),
                    title: Text(t.league),
                    subtitle: Text([t.place, t.season, t.country].whereType<String>().join(' · ')),
                  ),
              ],
            ),
          ),
        ],
        if (p.sidelined.isNotEmpty) ...[
          const SectionHeader('Injury history'),
          Card(
            child: Column(
              children: [
                for (final s in p.sidelined.take(8))
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.healing_rounded, color: AppColors.loss),
                    title: Text(s.type ?? 'Unavailable'),
                    subtitle: Text('${Fmt.shortDate(s.start)} – ${s.end == null ? 'ongoing' : Fmt.shortDate(s.end)}'),
                  ),
              ],
            ),
          ),
        ],
        const AttributionFooter(),
      ],
    );
  }

  static String _cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

  static const _statLabels = {
    'goals_p90': 'Goals / 90',
    'assists_p90': 'Assists / 90',
    'shots_p90': 'Shots / 90',
    'key_passes_p90': 'Key passes / 90',
    'passes_p90': 'Passes / 90',
    'pass_acc': 'Pass accuracy',
    'dribbles_p90': 'Dribbles / 90',
    'dribble_succ': 'Dribble success',
    'duels_p90': 'Duels / 90',
    'duel_won': 'Duels won',
    'tackles_p90': 'Tackles / 90',
    'interceptions_p90': 'Interceptions / 90',
    'shot_conv': 'Shot conversion',
    'yellow': 'Yellow cards',
    'red': 'Red cards',
    'pens': 'Penalties scored',
    'saves': 'Saves',
  };

  static String _fmtStat(String key, num v) {
    if (key == 'pass_acc' || key == 'dribble_succ' || key == 'duel_won' || key == 'shot_conv') return '${v.round()}%';
    if (key.endsWith('_p90')) return v.toStringAsFixed(2);
    return '${v.round()}';
  }
}

class _NumberGrid extends StatelessWidget {
  const _NumberGrid({required this.items});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth > 520 ? 4 : 3;
            final w = c.maxWidth / cols;
            return Wrap(
              children: [
                for (final (label, value) in items)
                  SizedBox(
                    width: w,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                      child: Column(
                        children: [
                          Text(value, style: theme.textTheme.titleLarge),
                          const SizedBox(height: 2),
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TransferRow extends StatelessWidget {
  const _TransferRow({required this.transfer});

  final PlayerTransfer transfer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = transfer;
    Widget club(String? name, String? badge, String? slug) => Expanded(
      child: InkWell(
        onTap: slug == null ? null : () => context.push('/team/$slug'),
        child: Row(
          children: [
            TeamBadge(url: badge, size: 24),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                shortTeamName(name ?? '?'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(Fmt.shortDate(t.date), style: theme.textTheme.labelMedium),
              const Spacer(),
              Text(
                t.feeEur != null && t.feeEur! > 0 ? Fmt.money(t.feeEur) : (t.type ?? 'Free / undisclosed'),
                style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              club(t.from, t.fromBadge, t.fromSlug),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Icon(Icons.arrow_forward_rounded, size: 18),
              ),
              club(t.to, t.toBadge, t.toSlug),
            ],
          ),
          if (t.marketValueEur != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Market value then: ${Fmt.money(t.marketValueEur)}',
                style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}

/// Simple radar (spider) chart for 0-100 axes.
class RadarChart extends StatelessWidget {
  const RadarChart({super.key, required this.axes, required this.color});

  final List<RadarAxis> axes;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomPaint(
      painter: _RadarPainter(
        axes: axes,
        color: color,
        grid: theme.colorScheme.outlineVariant,
        labelStyle: theme.textTheme.labelSmall!.copyWith(
          color: theme.colorScheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter({required this.axes, required this.color, required this.grid, required this.labelStyle});

  final List<RadarAxis> axes;
  final Color color;
  final Color grid;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 34;
    final n = axes.length;
    Offset point(int i, double r) {
      final angle = -math.pi / 2 + 2 * math.pi * i / n;
      return center + Offset(math.cos(angle) * r, math.sin(angle) * r);
    }

    final gridPaint = Paint()
      ..color = grid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var level = 1; level <= 4; level++) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final p = point(i, radius * level / 4);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, gridPaint);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(center, point(i, radius), gridPaint);
    }
    final shape = Path();
    for (var i = 0; i < n; i++) {
      final p = point(i, radius * axes[i].value / 100);
      i == 0 ? shape.moveTo(p.dx, p.dy) : shape.lineTo(p.dx, p.dy);
    }
    shape.close();
    canvas.drawPath(shape, Paint()..color = color.withValues(alpha: 0.28));
    canvas.drawPath(
      shape,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (var i = 0; i < n; i++) {
      final tp = TextPainter(
        text: TextSpan(text: '${axes[i].label}\n${axes[i].value.round()}', style: labelStyle),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 90);
      final p = point(i, radius + 20);
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => old.axes != axes || old.color != color;
}
