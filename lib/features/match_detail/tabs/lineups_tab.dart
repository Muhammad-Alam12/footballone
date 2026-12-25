import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/net_image.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/match.dart';
import '../../../data/models/match_detail.dart';

/// Lineups: both starting XIs on one full pitch (home at the bottom attacking
/// up, away at the top attacking down, like FotMob), then the selected team's
/// coach, substitutes with their minute on/off, and player ratings.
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
    final homeMarks =
        d.lineupHome?.marks(events: d.events, players: d.playersHome, isHome: true) ??
        const <LineupPlayer, LineupMarks>{};
    final awayMarks =
        d.lineupAway?.marks(events: d.events, players: d.playersAway, isHome: false) ??
        const <LineupPlayer, LineupMarks>{};
    final homePlaced = d.lineupHome?.placed();
    final awayPlaced = d.lineupAway?.placed();
    final hasPitch = homePlaced != null || awayPlaced != null;

    final team = _home ? d.match.home : d.match.away;
    final lineup = _home ? d.lineupHome : d.lineupAway;
    final placed = _home ? homePlaced : awayPlaced;
    final marks = _home ? homeMarks : awayMarks;
    final players = _home ? d.playersHome : d.playersAway;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasPitch) ...[
          const SectionHeader('Starting XI'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: FullPitch(
              home: d.match.home,
              away: d.match.away,
              homeLineup: d.lineupHome,
              awayLineup: d.lineupAway,
              homePlaced: homePlaced,
              awayPlaced: awayPlaced,
              homeMarks: homeMarks,
              awayMarks: awayMarks,
            ),
          ),
          if ((homePlaced != null && !homePlaced.fromGrid) || (awayPlaced != null && !awayPlaced.fromGrid))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text(
                'Positions approximated from the formation; the source gave no exact grid.',
                style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: SegmentedButton<bool>(
            key: const Key('lineup-team-selector'),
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
          if (placed == null && lineup.starters.isNotEmpty) ...[
            SectionHeader(
              'Starting XI',
              trailing: lineup.formation == null
                  ? null
                  : Text(
                      lineup.formation!,
                      style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary),
                    ),
            ),
            Card(
              child: Column(
                children: [for (final p in lineup.starters) _LineupRow(player: p, marks: marks[p])],
              ),
            ),
          ],
          if (lineup.coach != null) ...[
            const SectionHeader('Coach'),
            Card(
              child: ListTile(
                key: Key('coach-${_home ? 'home' : 'away'}'),
                leading: const Icon(Icons.person_pin_rounded),
                title: Text(lineup.coach!),
                subtitle: Text(team.displayName),
              ),
            ),
          ],
          if (lineup.subs.isNotEmpty) ...[
            const SectionHeader('Substitutes'),
            Card(
              child: Column(
                children: [
                  // Players who came on first, in order of the minute.
                  for (final p in [...lineup.subs]..sort((a, b) => _onOrder(marks[a]).compareTo(_onOrder(marks[b]))))
                    _LineupRow(player: p, marks: marks[p], isSub: true),
                ],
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

  static int _onOrder(LineupMarks? m) {
    final on = m?.subOn;
    if (on == null) return 1000;
    return on.split('+').map((p) => int.tryParse(p.trim()) ?? 0).fold(0, (a, b) => a + b);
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

/// "J.  McGinn" -> "McGinn"; "Alysson Edward" stays whole.
String pitchName(String name) {
  final s = name.replaceAll(RegExp(r'\s+'), ' ').trim();
  final dot = s.lastIndexOf('. ');
  return dot >= 0 ? s.substring(dot + 2) : s;
}

class _LineupRow extends StatelessWidget {
  const _LineupRow({required this.player, required this.marks, this.isSub = false});

  final LineupPlayer player;
  final LineupMarks? marks;
  final bool isSub;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = marks;
    final perf = m?.perf;
    final detail = <String>[
      if (player.number != null) '#${player.number}',
      ?_posName(player.pos),
      if (m?.subOn != null) "On ${m!.subOn}'${m.replaced == null ? '' : ' for ${pitchName(m.replaced!)}'}",
      if (m?.subOff != null) "Off ${m!.subOff}'",
    ];
    return ListTile(
      key: Key('lineup-row-${player.number}-${player.name}'),
      dense: true,
      onTap: perf == null || perf.slug.isEmpty ? null : () => context.push('/player/${perf.slug}'),
      leading: perf?.photo != null
          ? PlayerAvatar(url: perf!.photo, size: 34)
          : CircleAvatar(
              radius: 17,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              child: Text('${player.number ?? ''}', style: theme.textTheme.labelMedium),
            ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              perf?.name ?? player.name.replaceAll(RegExp(r'\s+'), ' ').trim(),
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: isSub && m?.subOn == null ? theme.colorScheme.onSurfaceVariant : null,
              ),
            ),
          ),
          if (m != null) ..._eventIcons(m, 14),
        ],
      ),
      subtitle: Text(detail.join(' · '), style: theme.textTheme.labelSmall),
      trailing: RatingChip(rating: m?.rating),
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

List<Widget> _eventIcons(LineupMarks m, double size) => [
  for (var i = 0; i < m.goals; i++)
    Padding(
      padding: const EdgeInsets.only(left: 3),
      child: Icon(Icons.sports_soccer_rounded, size: size, color: AppColors.green),
    ),
  for (var i = 0; i < m.ownGoals; i++)
    Padding(
      padding: const EdgeInsets.only(left: 3),
      child: Icon(Icons.sports_soccer_rounded, size: size, color: AppColors.loss),
    ),
  if (m.yellow && !m.red)
    const Padding(
      padding: EdgeInsets.only(left: 4),
      child: _MiniCard(color: AppColors.yellowCard),
    ),
  if (m.red)
    const Padding(
      padding: EdgeInsets.only(left: 4),
      child: _MiniCard(color: AppColors.redCard),
    ),
  if (m.subOn != null)
    Padding(
      padding: const EdgeInsets.only(left: 3),
      child: Icon(Icons.arrow_upward_rounded, size: size, color: AppColors.green),
    ),
  if (m.subOff != null)
    Padding(
      padding: const EdgeInsets.only(left: 3),
      child: Icon(Icons.arrow_downward_rounded, size: size, color: AppColors.loss),
    ),
];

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

/// Full vertical pitch with both XIs. Home: goalkeeper at the bottom, lines
/// upward, the team's left flank (grid column 1) on the screen's left. Away:
/// goalkeeper at the top, lines downward, mirrored so its left flank (column
/// 1) is on the screen's right, as seen from the stands.
class FullPitch extends StatelessWidget {
  const FullPitch({
    super.key,
    required this.home,
    required this.away,
    required this.homeLineup,
    required this.awayLineup,
    required this.homePlaced,
    required this.awayPlaced,
    required this.homeMarks,
    required this.awayMarks,
  });

  final TeamSide home;
  final TeamSide away;
  final TeamLineup? homeLineup;
  final TeamLineup? awayLineup;
  final PlacedLineup? homePlaced;
  final PlacedLineup? awayPlaced;
  final Map<LineupPlayer, LineupMarks> homeMarks;
  final Map<LineupPlayer, LineupMarks> awayMarks;

  /// Vertical centre of each row as a fraction of the pitch height.
  static List<double> rowYs(int rowCount, {required bool home}) {
    const gk = 0.055; // distance of the goalkeeper from his goal line
    const last = 0.43; // the most advanced line stays inside its own half
    return [
      for (var i = 0; i < rowCount; i++)
        () {
          final t = rowCount == 1 ? 0.0 : gk + i * (last - gk) / (rowCount - 1);
          return home ? 1 - t : t;
        }(),
    ];
  }

  /// Horizontal centre of player [index] in a row of [count] (left to right
  /// from the team's own view), as a fraction of the pitch width.
  static double colX(int index, int count, {required bool home}) {
    final x = (index + 1) / (count + 1);
    return home ? x : 1 - x;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        _PitchTeamBar(team: away, formation: awayLineup?.formation, color: AppColors.away),
        const SizedBox(height: 6),
        AspectRatio(
          aspectRatio: 0.64,
          child: LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth;
              final h = c.maxHeight;
              final children = <Widget>[];
              void place(PlacedLineup? placed, Map<LineupPlayer, LineupMarks> marks, bool isHome) {
                if (placed == null) return;
                final ys = rowYs(placed.rows.length, home: isHome);
                final widest = placed.rows.fold<int>(1, (a, r) => math.max(a, r.length));
                final slot = math.min(84.0, w / (widest + 0.4));
                for (var ri = 0; ri < placed.rows.length; ri++) {
                  final row = placed.rows[ri];
                  for (var ci = 0; ci < row.length; ci++) {
                    final p = row[ci];
                    final x = colX(ci, row.length, home: isHome) * w;
                    final y = ys[ri] * h;
                    children.add(
                      Positioned(
                        key: Key('pitch-${isHome ? 'home' : 'away'}-${p.number}-${p.name}'),
                        left: x - slot / 2,
                        top: y - 24,
                        width: slot,
                        child: _PitchPlayer(
                          player: p,
                          marks: marks[p],
                          color: isHome ? AppColors.home : AppColors.away,
                        ),
                      ),
                    );
                  }
                }
              }

              place(awayPlaced, awayMarks, false);
              place(homePlaced, homeMarks, true);
              return ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: CustomPaint(
                  painter: const FullPitchPainter(),
                  child: Stack(clipBehavior: Clip.none, children: children),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        _PitchTeamBar(team: home, formation: homeLineup?.formation, color: AppColors.home),
        if (homePlaced == null || awayPlaced == null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Starting XI not published for ${homePlaced == null ? home.displayName : away.displayName}.',
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}

class _PitchTeamBar extends StatelessWidget {
  const _PitchTeamBar({required this.team, required this.formation, required this.color});

  final TeamSide team;
  final String? formation;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        TeamBadge(url: team.crest, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            team.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall,
          ),
        ),
        if (formation != null)
          Text(formation!, style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary)),
      ],
    );
  }
}

class _PitchPlayer extends StatelessWidget {
  const _PitchPlayer({required this.player, required this.marks, required this.color});

  final LineupPlayer player;
  final LineupMarks? marks;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final m = marks;
    final p = m?.perf;
    final isGk = (player.pos ?? '').toUpperCase().startsWith('G');
    return GestureDetector(
      onTap: p == null || p.slug.isEmpty ? null : () => context.push('/player/${p.slug}'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 52,
            height: 34,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isGk ? AppColors.yellowCard : color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))],
                  ),
                  child: Text(
                    '${player.number ?? ''}',
                    style: const TextStyle(color: AppColors.navy900, fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ),
                if (m?.rating != null)
                  Positioned(right: -6, top: -6, child: RatingChip(rating: m!.rating, small: true)),
                if (m != null && (m.goals > 0 || m.ownGoals > 0))
                  Positioned(
                    left: -2,
                    bottom: -2,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.sports_soccer_rounded, size: 13, color: m.goals > 0 ? Colors.white : AppColors.loss),
                        if (m.goals + m.ownGoals > 1)
                          Text(
                            '${m.goals + m.ownGoals}',
                            style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
                          ),
                      ],
                    ),
                  ),
                if (m != null && (m.yellow || m.red))
                  Positioned(
                    left: 2,
                    top: -4,
                    child: _MiniCard(color: m.red ? AppColors.redCard : AppColors.yellowCard),
                  ),
                if (m?.subOff != null)
                  Positioned(
                    right: -2,
                    bottom: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(4)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.arrow_downward_rounded, size: 10, color: Color(0xFFFF8A80)),
                          Text(
                            "${m!.subOff}'",
                            style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            pitchName(player.name),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              shadows: [Shadow(color: Colors.black54, blurRadius: 3)],
            ),
          ),
        ],
      ),
    );
  }
}

/// Full pitch markings: stripes, touchlines, halfway line, centre circle,
/// both penalty areas, goal areas and penalty arcs.
class FullPitchPainter extends CustomPainter {
  const FullPitchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const stripes = 12;
    final stripe = size.height / stripes;
    for (var i = 0; i < stripes; i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, i * stripe, size.width, stripe + 0.5),
        Paint()..color = i.isEven ? const Color(0xFF1C7A45) : const Color(0xFF1A7040),
      );
    }
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    const inset = 8.0;
    final f = Rect.fromLTWH(inset, inset, size.width - inset * 2, size.height - inset * 2);
    canvas.drawRect(f, line);
    canvas.drawLine(Offset(f.left, f.center.dy), Offset(f.right, f.center.dy), line);
    canvas.drawCircle(f.center, f.width * 0.14, line);
    canvas.drawCircle(f.center, 2.5, Paint()..color = Colors.white.withValues(alpha: 0.6));
    final boxW = f.width * 0.58;
    final boxH = f.height * 0.13;
    final sixW = f.width * 0.27;
    final sixH = f.height * 0.045;
    for (final top in [true, false]) {
      final y = top ? f.top : f.bottom;
      final dir = top ? 1.0 : -1.0;
      canvas.drawRect(Rect.fromLTRB(f.center.dx - boxW / 2, y, f.center.dx + boxW / 2, y + dir * boxH), line);
      canvas.drawRect(Rect.fromLTRB(f.center.dx - sixW / 2, y, f.center.dx + sixW / 2, y + dir * sixH), line);
      canvas.drawArc(
        Rect.fromCircle(center: Offset(f.center.dx, y + dir * boxH * 0.72), radius: f.width * 0.1),
        top ? 0.2 * math.pi : 1.2 * math.pi,
        0.6 * math.pi,
        false,
        line,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
