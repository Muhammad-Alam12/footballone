import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/net_image.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/match.dart';
import '../../../data/models/match_detail.dart';

class InjuriesTab extends StatelessWidget {
  const InjuriesTab({super.key, required this.detail});

  final MatchDetail detail;

  @override
  Widget build(BuildContext context) {
    if (detail.injuries.isEmpty) {
      return const SizedBox(
        height: 300,
        child: EmptyView(
          icon: Icons.healing_rounded,
          title: 'No injuries or suspensions reported',
          message: 'Availability news appears here when the source publishes it.',
        ),
      );
    }
    final home = detail.injuries.where((i) => i.isHome).toList();
    final away = detail.injuries.where((i) => !i.isHome).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Section(team: detail.match.home, injuries: home),
        _Section(team: detail.match.away, injuries: away),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.team, required this.injuries});

  final TeamSide team;
  final List<Injury> injuries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(team.displayName, trailing: TeamBadge(url: team.crest, size: 20)),
        Card(
          child: injuries.isEmpty
              ? const ListTile(title: Text('No absences reported'))
              : Column(
                  children: [
                    for (final i in injuries)
                      ListTile(
                        dense: true,
                        leading: Icon(
                          _isSuspension(i.reason) ? Icons.style_rounded : Icons.local_hospital_rounded,
                          color: _isSuspension(i.reason) ? AppColors.redCard : AppColors.loss,
                        ),
                        title: Text(i.player, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                        subtitle: Text(i.reason ?? 'Unavailable'),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  static bool _isSuspension(String? reason) {
    final r = (reason ?? '').toLowerCase();
    return r.contains('card') || r.contains('suspen');
  }
}
