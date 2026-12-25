import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/providers/providers.dart';
import '../../core/widgets/common.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final source = ref.watch(footballDataSourceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const SectionHeader('Appearance'),
          Card(
            child: RadioGroup<ThemeMode>(
              groupValue: mode,
              onChanged: (m) => ref.read(themeModeProvider.notifier).set(m ?? ThemeMode.dark),
              child: const Column(
                children: [
                  RadioListTile(value: ThemeMode.dark, title: Text('Dark'), secondary: Icon(Icons.dark_mode_rounded)),
                  RadioListTile(
                    value: ThemeMode.light,
                    title: Text('Light'),
                    secondary: Icon(Icons.light_mode_rounded),
                  ),
                  RadioListTile(
                    value: ThemeMode.system,
                    title: Text('Follow system'),
                    secondary: Icon(Icons.brightness_auto_rounded),
                  ),
                ],
              ),
            ),
          ),
          const SectionHeader('Data'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.dns_outlined),
                  title: const Text('Data source'),
                  subtitle: Text('${source.name} · ${AppConfig.baseUrl}'),
                ),
                const ListTile(
                  leading: Icon(Icons.speed_rounded),
                  title: Text('Request pacing'),
                  subtitle: Text(
                    'At most one request per second; responses are cached '
                    '(live 30 s, fixtures 5 min, tables 30 min, profiles 24 h).',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.delete_sweep_outlined),
                  title: const Text('Clear cached data'),
                  subtitle: const Text('Frees storage; data downloads again as you browse.'),
                  onTap: () async {
                    await ref.read(footballDataSourceProvider).clearCache();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cache cleared')));
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.auto_awesome_rounded),
                  title: const Text('Show the introduction again'),
                  subtitle: const Text('Replays the welcome pages and favourite picker.'),
                  onTap: () async {
                    await ref.read(onboardingCompletedProvider.notifier).reset();
                    if (context.mounted) context.go('/onboarding');
                  },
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
