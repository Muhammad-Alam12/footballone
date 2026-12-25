import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goalpulse/app.dart';
import 'package:goalpulse/core/providers/providers.dart';
import 'package:goalpulse/core/router/app_router.dart';
import 'package:goalpulse/core/widgets/net_image.dart';
import 'package:goalpulse/data/onboarding/onboarding_store.dart';
import 'package:goalpulse/features/splash/splash_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Future<(Widget, SharedPreferences)> launch(Map<String, Object> prefsValues) async {
  SharedPreferences.setMockInitialValues(prefsValues);
  final prefs = await SharedPreferences.getInstance();
  final app = ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      footballDataSourceProvider.overrideWithValue(FixtureDataSource()),
      routerProvider.overrideWithValue(createRouter(initialLocation: '/splash')),
    ],
    child: const GoalPulseApp(),
  );
  return (app, prefs);
}

Future<void> settle(WidgetTester tester, [int steps = 20]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => NetImage.disableNetwork = true);

  group('first-launch flag', () {
    test('defaults to not completed and persists once completed', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = OnboardingStore(prefs);
      expect(store.completed, isFalse);
      expect(routeAfterSplash(onboardingCompleted: store.completed), '/onboarding');
      await store.complete();
      expect(OnboardingStore(await SharedPreferences.getInstance()).completed, isTrue);
      expect(routeAfterSplash(onboardingCompleted: true), '/matches');
      await store.reset();
      expect(store.completed, isFalse);
    });
  });

  testWidgets('first launch: splash -> onboarding -> pick favourites -> app', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final (app, prefs) = await launch({});
    await tester.pumpWidget(app);
    expect(find.byType(SplashArt), findsOneWidget);
    expect(find.text('GoalPulse', findRichText: true), findsOneWidget);
    await settle(tester); // 2 s: splash finishes
    expect(find.text('Live scores in real time'), findsOneWidget);
    expect(find.byKey(const Key('onboarding-dots')), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Next'));
      await settle(tester, 6);
    }
    expect(find.text('Follow your favourites'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pick-premier-league')));
    await tester.pump();
    await tester.dragUntilVisible(
      find.byKey(const Key('pick-arsenal-football-club')),
      find.byType(ListView),
      const Offset(0, -120),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('pick-arsenal-football-club')));
    await tester.pump();
    expect(find.text('Get started · 2'), findsOneWidget);
    await tester.tap(find.text('Get started · 2'));
    await settle(tester, 10);

    expect(prefs.getBool(OnboardingStore.key), isTrue);
    final favs = prefs.getString('favorites.v1') ?? prefs.getKeys().map((k) => '${prefs.get(k)}').join();
    expect(favs, contains('arsenal-football-club'));
    expect(favs, contains('premier-league'));
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 12);
  });

  testWidgets('Skip finishes onboarding without picks', (tester) async {
    final (app, prefs) = await launch({});
    await tester.pumpWidget(app);
    await settle(tester);
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await settle(tester, 10);
    expect(prefs.getBool(OnboardingStore.key), isTrue);
    expect(find.text('Live scores in real time'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 12);
  });

  testWidgets('later launches go from the splash straight to Matches', (tester) async {
    final (app, _) = await launch({OnboardingStore.key: true});
    await tester.pumpWidget(app);
    await settle(tester);
    expect(find.text('Live scores in real time'), findsNothing);
    expect(find.text('Finished'), findsOneWidget); // Matches tab bar
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 12);
  });
}
