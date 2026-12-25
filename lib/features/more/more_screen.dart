import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, Color color, String title, String subtitle, String route) => ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: color),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => context.push(route),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        children: [
          const SectionHeader('Explore'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                tile(
                  Icons.emoji_events_rounded,
                  AppColors.yellowCard,
                  'World Cup 2026',
                  'Groups, bracket, leaders and venues',
                  '/worldcup',
                ),
                tile(
                  Icons.swap_horiz_rounded,
                  AppColors.away,
                  'Transfers',
                  'Record fees and most valuable players',
                  '/transfers',
                ),
                tile(
                  Icons.sports_soccer_rounded,
                  AppColors.green,
                  'All-time top scorers',
                  'Career goal leaders',
                  '/top-scorers',
                ),
              ],
            ),
          ),
          const SectionHeader('App'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                tile(Icons.tune_rounded, AppColors.draw, 'Settings', 'Theme and cache', '/settings'),
                tile(
                  Icons.info_outline_rounded,
                  AppColors.draw,
                  'About ${AppConfig.appName}',
                  'Version, data source and terms',
                  '/about',
                ),
              ],
            ),
          ),
          const AttributionFooter(),
        ],
      ),
    );
  }
}
