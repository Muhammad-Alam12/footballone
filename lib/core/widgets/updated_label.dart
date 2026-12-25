import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';
import '../utils/formatters.dart';

/// Subtle "Updated 13:05" line: when the data on screen was fetched. Shows
/// the date too when the data is from an earlier day.
class UpdatedLabel extends ConsumerWidget {
  const UpdatedLabel({super.key});

  static String format(DateTime at, {DateTime? now}) {
    final local = at.toLocal();
    final today = Fmt.dateOnly(now ?? DateTime.now());
    final sameDay = Fmt.dateOnly(local) == today;
    return sameDay ? 'Updated ${Fmt.time(local)}' : 'Updated ${Fmt.dayMonth(local)}, ${Fmt.time(local)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.watch(lastUpdatedProvider);
    final theme = Theme.of(context);
    return ValueListenableBuilder<DateTime?>(
      valueListenable: notifier,
      builder: (context, at, _) {
        if (at == null) return const SizedBox(height: 4);
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            format(at),
            key: const Key('updated-label'),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        );
      },
    );
  }
}
