import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/net_image.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/match.dart';
import '../../../data/models/match_detail.dart';

class LineupsTab extends StatefulWidget {
  const LineupsTab({super.key, required this.detail});

  final MatchDetail detail;

  @override
  State<LineupsTab> createState() => _LineupsTabState();
}

class _LineupsTabState extends State<LineupsTab> {
  bool _home = true;

  @override
  Widget build(BuildContext context) {
    final d = widget.detail;
    if (!d.hasLineups) {
      return SizedBox(
        height: 320,
        child: EmptyView(
          icon: Icons.groups_2_outlined,
          title: d.match.isUpcoming ? 'Lineups not announced yet' : 'No lineups available',
          message: d.match.isUpcoming
              ? 'Starting XIs are usually confirmed about an hour before kick-off.'
              : 'This competition does not publish lineups.',
        ),
      );
    }
    final team = _home ? d.match.home : d.match.away;
    final lineup = _home ? d.lineupHome : d.lineupAway;
    final players = _home ? d.playersHome : d.playersAway;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: true, label: _SegLabel(team: d.match.home)),
              ButtonSegment(value: false, label: _SegLabel(team: d.match.away)),
            ],
            selected: {_home},
            onSelectionChanged: (s) => setState(() => _home = s.first),
          ),
        ),
        if (lineup != null && !lineup.isEmpty) ...[
          SectionHeader(
            'Starting XI',
            trailing: lineup.formation == null
                ? null
                : Text(
                    lineup.formation!,
                    style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary),
                  ),
          ),
          if (lineup.hasGrid)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _Pitch(lineup: lineup, players: players, color: _home ? AppColors.home : AppColors.away),
            )
          else
            Card(
              child: Column(
                children: [for (final p in lineup.starters) _LineupRow(player: p, players: players)],
              ),
            ),
          if (lineup.coach != null) ...[
            const SectionHeader('Coach'),
            Card(
              child: ListTile(leading: const Icon(Icons.person_pin_rounded), title: Text(lineup.coach!)),
            ),
          ],
          if (lineup.subs.isNotEmpty) ...[
            const SectionHeader('Substitutes'),
            Card(
              child: Column(
                children: [for (final p in lineup.subs) _LineupRow(player: p, players: players)],
              ),
            ),
          ],
        ],
        if (players.isNotEmpty) ...[
          SectionHeader('Player ratings · ${team.displayName}'),
          Card(
            child: Column(
              children: [
                for (final p in [...players]..sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0)))
                  _RatingRow(player: p),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SegLabel extends StatelessWidget {
  const _SegLabel({required this.team});

  final TeamSide team;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TeamBadge(url: team.crest, size: 18),
        const SizedBox(width: 6),
        Flexible(child: Text(team.displayName, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}

class _LineupRow extends StatelessWidget {
  const _LineupRow({required this.player, required this.players});

  final LineupPlayer player;
  final List<PlayerPerformance> players;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final perf = matchPerformance(player.name, players);
    return ListTile(
      dense: true,
      onTap: perf == null || perf.slug.isEmpty ? null : () => context.push('/player/${perf.slug}'),
      leading: perf?.photo != null
          ? PlayerAvatar(url: perf!.photo, size: 34)
          : CircleAvatar(
              radius: 17,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              child: Text('${player.number ?? ''}', style: theme.textTheme.labelMedium),
            ),
      title: Text(perf?.name ?? player.name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
      subtitle: Text(
        [if (player.number != null) '#${player.number}', _posName(player.pos)].whereType<String>().join(' · '),
        style: theme.textTheme.labelSmall,
      ),
      trailing: RatingChip(rating: perf?.rating),
    );
  }

  static String? _posName(String? pos) => switch (pos) {
    'G' => 'Goalkeeper',
    'D' => 'Defender',
    'M' => 'Midfielder',
    'F' => 'Forward',
    _ => pos,
  };
}

class _RatingRow extends StatelessWidget {
  const _RatingRow({required this.player});

  final PlayerPerformance player;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = player;
    return ListTile(
      dense: true,
      onTap: p.slug.isEmpty ? null : () => context.push('/player/${p.slug}'),
      leading: PlayerAvatar(url: p.photo, size: 36),
      title: Text(p.name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
      subtitle: Text(
        [p.position, if (p.minutes != null) "${p.minutes}'"].whereType<String>().join(' · '),
        style: theme.textTheme.labelSmall,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < p.goals; i++) const Icon(Icons.sports_soccer_rounded, size: 15, color: AppColors.green),
          if (p.assists > 0) ...[
            const SizedBox(width: 2),
            Text(
              'A${p.assists > 1 ? p.assists : ''}',
              style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
          ],
          if (p.yellow > 0)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: _MiniCard(color: AppColors.yellowCard),
            ),
          if (p.red > 0)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: _MiniCard(color: AppColors.redCard),
            ),
          const SizedBox(width: 8),
          SizedBox(
            width: 38,
            child: Align(
              alignment: Alignment.centerRight,
              child: RatingChip(rating: p.rating),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 9,
    height: 12,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
  );
}

/// Vertical half-pitch with players placed by the API's "row:col" grid
/// (row 1 = goalkeeper, at the bottom).
class _Pitch extends StatelessWidget {
  const _Pitch({required this.lineup, required this.players, required this.color});

  final TeamLineup lineup;
  final List<PlayerPerformance> players;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final rows = <int, List<LineupPlayer>>{};
    for (final p in lineup.starters) {
      rows.putIfAbsent(p.gridRow!, () => []).add(p);
    }
    final rowKeys = rows.keys.toList()..sort();
    final rowCount = rowKeys.length;
    return AspectRatio(
      aspectRatio: 0.78,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth;
          final h = c.maxHeight;
          final children = <Widget>[];
          for (var ri = 0; ri < rowCount; ri++) {
            final row = rows[rowKeys[ri]]!..sort((a, b) => a.gridCol!.compareTo(b.gridCol!));
            // GK sits near the bottom; the last line near the top.
            final y = h * (0.90 - (rowCount == 1 ? 0 : ri * 0.78 / (rowCount - 1)));
            for (var ci = 0; ci < row.length; ci++) {
              final x = w * (ci + 1) / (row.length + 1);
              children.add(
                Positioned(
                  left: x - 40,
                  top: y - 30,
                  width: 80,
                  child: _PitchPlayer(player: row[ci], perf: matchPerformance(row[ci].name, players), color: color),
                ),
              );
            }
          }
          return ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: CustomPaint(
              painter: _PitchPainter(),
              child: Stack(children: children),
            ),
          );
        },
      ),
    );
  }
}

class _PitchPlayer extends StatelessWidget {
  const _PitchPlayer({required this.player, required this.perf, required this.color});

  final LineupPlayer player;
  final PlayerPerformance? perf;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = perf;
    return GestureDetector(
      onTap: p == null || p.slug.isEmpty ? null : () => context.push('/player/${p.slug}'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: player.pos == 'G' ? AppColors.yellowCard : color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))],
                ),
                child: Text(
                  '${player.number ?? ''}',
                  style: const TextStyle(color: AppColors.navy900, fontWeight: FontWeight.w900, fontSize: 13),
                ),
              ),
              if (p?.rating != null) Positioned(right: -16, top: -6, child: RatingChip(rating: p!.rating, small: true)),
              if ((p?.goals ?? 0) > 0)
                const Positioned(
                  left: -8,
                  bottom: -2,
                  child: Icon(Icons.sports_soccer_rounded, size: 14, color: Colors.white),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            _shortName(player.name),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              shadows: [Shadow(color: Colors.black54, blurRadius: 3)],
            ),
          ),
        ],
      ),
    );
  }

  static String _shortName(String name) {
    final dot = name.lastIndexOf('. ');
    return dot >= 0 ? name.substring(dot + 2) : name;
  }
}

class _PitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stripe = size.height / 10;
    for (var i = 0; i < 10; i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, i * stripe, size.width, stripe),
        Paint()..color = i.isEven ? const Color(0xFF1C7A45) : const Color(0xFF1A7040),
      );
    }
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final inset = 10.0;
    final field = Rect.fromLTWH(inset, inset, size.width - inset * 2, size.height - inset * 2);
    canvas.drawRect(field, line);
    // Halfway line at the top with the centre circle.
    canvas.drawArc(
      Rect.fromCircle(center: Offset(size.width / 2, inset), radius: size.width * 0.14),
      0,
      math.pi,
      false,
      line,
    );
    // Penalty and goal areas at the bottom.
    final boxW = field.width * 0.6;
    final boxH = field.height * 0.17;
    canvas.drawRect(Rect.fromLTWH((size.width - boxW) / 2, field.bottom - boxH, boxW, boxH), line);
    final sixW = field.width * 0.28;
    final sixH = field.height * 0.06;
    canvas.drawRect(Rect.fromLTWH((size.width - sixW) / 2, field.bottom - sixH, sixW, sixH), line);
    canvas.drawArc(
      Rect.fromCircle(center: Offset(size.width / 2, field.bottom - boxH), radius: field.width * 0.1),
      math.pi,
      math.pi,
      false,
      line,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
