import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const SizedBox(height: 24),
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.green, AppColors.greenDark]),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.sports_soccer_rounded, size: 52, color: AppColors.navy900),
            ),
          ),
          const SizedBox(height: 12),
          Center(child: Text(AppConfig.appName, style: theme.textTheme.headlineSmall)),
          Center(
            child: Text(
              'Version ${AppConfig.appVersion}',
              style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          const SectionHeader('Data'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.dataset_linked_outlined),
                  title: const Text(AppConfig.attributionLabel),
                  subtitle: const Text(
                    'Scores, fixtures, tables, lineups, statistics, players and transfers are '
                    'provided by the AlmanacStats public API.',
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded),
                  onTap: () => openExternal(AppConfig.attributionUrl),
                ),
                const ListTile(
                  leading: Icon(Icons.gavel_outlined),
                  title: Text('Terms of use'),
                  subtitle: Text(
                    'GoalPulse follows the AlmanacStats terms: requests are paced to about one per '
                    'second, responses are cached on the device, the source is credited on every match '
                    'screen, and the data is not resold.',
                  ),
                ),
                const ListTile(
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text('Predictions and odds'),
                  subtitle: Text(
                    'Shown as probabilities for information only. GoalPulse does not offer or '
                    'promote betting.',
                  ),
                ),
              ],
            ),
          ),
          const SectionHeader('App'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Open-source licences'),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: AppConfig.appName,
                    applicationVersion: AppConfig.appVersion,
                  ),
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
