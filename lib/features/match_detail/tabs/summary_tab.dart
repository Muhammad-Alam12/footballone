import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/match_detail.dart';

class SummaryTab extends StatelessWidget {
  const SummaryTab({super.key, required this.detail});

  final MatchDetail detail;

  @override
  Widget build(BuildContext context) {
    final m = detail.match;
    final events = detail.events;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (events.isEmpty)
          SizedBox(
            height: 260,
            child: EmptyView(
              icon: Icons.timeline_rounded,
              title: m.isUpcoming ? 'Match not started' : 'No events recorded',
              message: m.isUpcoming
                  ? 'Goals, cards and substitutions will appear here once the match kicks off.'
                  : 'This competition does not publish a timeline for this match.',
            ),
          )
        else ...[
          const SectionHeader('Timeline'),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: _timeline(context, events)),
            ),
          ),
        ],
        const SectionHeader('Match info'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              runSpacing: 14,
              children: [
                for (final tile in [
                  if (m.startAt != null)
                    InfoTile(
                      icon: Icons.event_rounded,
                      label: 'Kick-off',
                      value: '${Fmt.fullDate(m.startAt)}, ${Fmt.time(m.startAt)}',
                    ),
                  if (m.league != null)
                    InfoTile(icon: Icons.emoji_events_outlined, label: 'Competition', value: m.league!.displayName),
                  if (m.round != null) InfoTile(icon: Icons.flag_outlined, label: 'Round', value: m.round!),
                  if (m.venue?.name != null)
                    InfoTile(icon: Icons.stadium_outlined, label: 'Venue', value: m.venue!.label),
                  if (detail.referee != null)
                    InfoTile(icon: Icons.sports_outlined, label: 'Referee', value: detail.referee!),
                  if (detail.halfTime != null)
                    InfoTile(icon: Icons.timelapse_rounded, label: 'Half-time', value: detail.halfTime.toString()),
                  if (detail.extraTime != null)
                    InfoTile(icon: Icons.more_time_rounded, label: 'Extra time', value: detail.extraTime.toString()),
                  if (detail.penalties != null)
                    InfoTile(icon: Icons.sports_soccer_rounded, label: 'Penalties', value: detail.penalties.toString()),
                ])
                  FractionallySizedBox(
                    widthFactor: 0.5,
                    child: Padding(padding: const EdgeInsets.only(right: 8), child: tile),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _timeline(BuildContext context, List<MatchEvent> events) {
    final widgets = <Widget>[];
    var halfTimeShown = false;
    for (final e in events) {
      if (!halfTimeShown && e.sortMinute > 45 && !(e.minute ?? '').startsWith('45')) {
        halfTimeShown = true;
        widgets.add(_Divider(label: detail.halfTime == null ? 'Half-time' : 'HT  ${detail.halfTime}'));
      }
      widgets.add(_EventRow(event: e));
    }
    return widgets;
  }
}

class _Divider extends StatelessWidget {
  const _Divider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event});

  final MatchEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = event;
    final content = _content(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: e.isHome ? Align(alignment: Alignment.centerRight, child: content) : const SizedBox(),
          ),
          Container(
            width: 46,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: e.isGoal
                  ? theme.colorScheme.primary.withValues(alpha: 0.16)
                  : theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              e.minute == null ? '–' : "${e.minute}'",
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: e.isGoal ? theme.colorScheme.primary : null,
              ),
            ),
          ),
          Expanded(
            child: e.isHome ? const SizedBox() : Align(alignment: Alignment.centerLeft, child: content),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    final e = event;
    final align = e.isHome ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final textAlign = e.isHome ? TextAlign.right : TextAlign.left;
    final icon = _icon();
    String title;
    String? subtitle;
    switch (e.kind) {
      case EventKind.substitution:
        title = e.assist ?? 'Substitution';
        subtitle = e.player == null ? null : 'Off: ${e.player}';
      case EventKind.goal:
      case EventKind.penaltyGoal:
      case EventKind.ownGoal:
        title = e.player ?? 'Goal';
        subtitle = [
          if (e.kind == EventKind.penaltyGoal) 'Penalty',
          if (e.kind == EventKind.ownGoal) 'Own goal',
          if (e.assist != null) 'Assist: ${e.assist}',
        ].join(' · ');
        if (subtitle.isEmpty) subtitle = null;
      case EventKind.missedPenalty:
        title = e.player ?? 'Penalty';
        subtitle = 'Missed penalty';
      default:
        title = e.player ?? e.detail ?? e.type;
        subtitle = [e.detail, e.comment].whereType<String>().join(' · ');
        if (subtitle.isEmpty) subtitle = null;
    }
    final text = Flexible(
      child: Column(
        crossAxisAlignment: align,
        children: [
          Text(
            title,
            textAlign: textAlign,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: e.isGoal ? FontWeight.w800 : FontWeight.w600,
              color: e.kind == EventKind.substitution ? AppColors.win : null,
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle,
              textAlign: textAlign,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: e.kind == EventKind.substitution ? AppColors.loss : theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: e.isHome ? [text, const SizedBox(width: 8), icon] : [icon, const SizedBox(width: 8), text],
    );
  }

  Widget _icon() {
    switch (event.kind) {
      case EventKind.goal:
      case EventKind.penaltyGoal:
        return const Icon(Icons.sports_soccer_rounded, size: 20, color: AppColors.green);
      case EventKind.ownGoal:
        return const Icon(Icons.sports_soccer_rounded, size: 20, color: AppColors.loss);
      case EventKind.missedPenalty:
        return const Icon(Icons.close_rounded, size: 20, color: AppColors.loss);
      case EventKind.yellowCard:
        return const _Card(color: AppColors.yellowCard);
      case EventKind.redCard:
        return const _Card(color: AppColors.redCard);
      case EventKind.secondYellow:
        return const _Card(color: AppColors.redCard, second: true);
      case EventKind.substitution:
        return const Icon(Icons.swap_vert_rounded, size: 20, color: AppColors.away);
      case EventKind.var_:
        return const Icon(Icons.tv_rounded, size: 18, color: AppColors.away);
      case EventKind.other:
        return const Icon(Icons.info_outline_rounded, size: 18);
    }
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.color, this.second = false});

  final Color color;
  final bool second;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 20,
      child: Stack(
        children: [
          if (second)
            Positioned(
              left: 0,
              top: 0,
              child: Container(
                width: 11,
                height: 15,
                decoration: BoxDecoration(color: AppColors.yellowCard, borderRadius: BorderRadius.circular(2)),
              ),
            ),
          Positioned(
            right: 2,
            bottom: 1,
            child: Container(
              width: 11,
              height: 15,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
            ),
          ),
        ],
      ),
    );
  }
}
