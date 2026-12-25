import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goalpulse/app.dart';
import 'package:goalpulse/core/providers/providers.dart';
import 'package:goalpulse/core/router/app_router.dart';
import 'package:goalpulse/core/theme/app_theme.dart';
import 'package:goalpulse/core/utils/json.dart';
import 'package:goalpulse/core/widgets/net_image.dart';
import 'package:goalpulse/data/models/match.dart';
import 'package:goalpulse/features/matches/widgets/match_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Future<Widget> appWith(String location) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      footballDataSourceProvider.overrideWithValue(FixtureDataSource()),
      routerProvider.overrideWithValue(createRouter(initialLocation: location)),
    ],
    child: const GoalPulseApp(),
  );
}

/// Taps a tab (scrolling the tab bar if needed) and lets the page settle.
Future<void> openTab(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pump();
  await tester.tap(find.text(label));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 100));
}

/// Unmounts the app so periodic timers (live refresh) are cancelled.
Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(() => NetImage.disableNetwork = true);

  testWidgets('MatchTile shows teams, score and live minute', (tester) async {
    final live = listOf(fixtureData('live'), MatchSummary.fromJson).firstWhere((m) => m.status == 'LIVE');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(body: MatchTile(match: live)),
      ),
    );
    expect(find.text(live.home.displayName), findsOneWidget);
    expect(find.text(live.away.displayName), findsOneWidget);
    expect(find.text("${live.minute}'"), findsOneWidget);
    expect(find.text('${live.home.score}'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('app shell shows bottom navigation and matches', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(await appWith('/matches'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    for (final label in ['Matches', 'Leagues', 'Favourites', 'Search', 'More']) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('Live'), findsWidgets);
    expect(find.text('Finished'), findsOneWidget);
    expect(find.text('Upcoming'), findsOneWidget);
    // Live fixture data is grouped by league; Algeria's Ligue 1 appears.
    expect(find.textContaining('Ligue 1'), findsWidgets);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('match detail renders all tabs for a rich match', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(await appWith('/match/492125'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Full-time'), findsOneWidget);
    expect(find.text('Igor Jesus'), findsWidgets);
    await openTab(tester, 'Lineups');
    expect(find.text('3-4-2-1'), findsOneWidget);
    expect(find.text('Sels'), findsOneWidget, reason: 'pitch view uses the formation grid');
    await openTab(tester, 'Stats');
    expect(find.text('Expected goals (xG)'), findsOneWidget);
    expect(find.text('1.54'), findsOneWidget);
    await openTab(tester, 'H2H & Form');
    expect(find.text('Head-to-head'.toUpperCase()), findsOneWidget);
    await openTab(tester, 'Prediction');
    expect(find.textContaining('Double chance'), findsOneWidget);
    await openTab(tester, 'Injuries');
    expect(find.text('N. Dominguez'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Data: almanacstats.com'), findsWidgets);
    await unmount(tester);
  });

  testWidgets('match detail handles a small competition with empty data', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(await appWith('/match/501941'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await openTab(tester, 'Lineups');
    expect(find.text('No lineups available'), findsOneWidget);
    await openTab(tester, 'Stats');
    expect(find.text('No statistics available'), findsOneWidget);
    await openTab(tester, 'Prediction');
    expect(find.text('No prediction for this match'), findsOneWidget);
    await openTab(tester, 'Injuries');
    expect(find.text('No injuries or suspensions reported'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('league, team and player pages render from fixtures', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final route in [
      '/league/premier-league',
      '/team/chelsea-football-club',
      '/player/cole-palmer',
      '/worldcup',
      '/transfers',
    ]) {
      await tester.pumpWidget(await appWith(route));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: route);
      await unmount(tester);
    }
  });
}
