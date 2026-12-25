// v1.0.1 screens: splash frames, onboarding pages and the full-pitch lineup.
// Run: flutter test screenshots/v101_screenshots_test.dart --update-goldens
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goalpulse/core/providers/providers.dart';
import 'package:goalpulse/core/theme/app_theme.dart';
import 'package:goalpulse/core/widgets/net_image.dart';
import 'package:goalpulse/data/models/match_detail.dart';
import 'package:goalpulse/features/match_detail/tabs/lineups_tab.dart';
import 'package:goalpulse/features/onboarding/onboarding_screen.dart';
import 'package:goalpulse/features/splash/splash_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/helpers.dart';
import 'screenshots_test.dart' show loadFonts;

Future<Widget> scoped(Widget child) async {
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      footballDataSourceProvider.overrideWithValue(FixtureDataSource()),
    ],
    child: MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.dark(), home: child),
  );
}

void main() {
  setUpAll(() async {
    NetImage.disableNetwork = true;
    await loadFonts();
  });

  Future<void> shot(WidgetTester tester, String name, Widget child, {Size size = const Size(412, 892)}) async {
    await tester.binding.setSurfaceSize(size);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(await scoped(child));
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
    await tester.pumpWidget(const SizedBox());
  }

  for (final (name, t) in [('splash_start', 0.3), ('splash', 0.62), ('splash_end', 1.0)]) {
    testWidgets('shot $name', (tester) async {
      await shot(
        tester,
        name,
        Scaffold(
          backgroundColor: AppColors.navy800,
          body: Center(child: SplashArt(t: t)),
        ),
      );
    });
  }

  for (var i = 0; i < 4; i++) {
    testWidgets('shot onboarding_${i + 1}', (tester) async {
      await shot(tester, 'onboarding_${i + 1}', OnboardingScreen(animate: false, initialPage: i));
    });
  }

  testWidgets('shot match_lineups_pitch', (tester) async {
    final d = MatchDetail.fromJson(fixtureMap('match_detail_lineups_pl'));
    await shot(
      tester,
      'match_lineups_pitch',
      Scaffold(
        appBar: AppBar(title: const Text('Chelsea 0 - 2 Aston Villa · Lineups')),
        body: SingleChildScrollView(child: LineupsTab(detail: d)),
      ),
      size: const Size(412, 1500),
    );
  });
}
