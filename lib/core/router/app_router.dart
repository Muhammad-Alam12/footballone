import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/favorites/favorites_screen.dart';
import '../../features/leagues/league_screen.dart';
import '../../features/leagues/leagues_screen.dart';
import '../../features/match_detail/match_detail_screen.dart';
import '../../features/matches/matches_screen.dart';
import '../../features/more/about_screen.dart';
import '../../features/more/more_screen.dart';
import '../../features/more/settings_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/player/player_screen.dart';
import '../../features/scorers/top_scorers_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/shell/home_shell.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/team/team_screen.dart';
import '../../features/transfers/transfers_screen.dart';
import '../../features/world_cup/world_cup_screen.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createRouter({String initialLocation = '/matches'}) => GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: initialLocation,
  routes: [
    GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
    GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => HomeShell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [GoRoute(path: '/matches', builder: (_, _) => const MatchesScreen())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/leagues', builder: (_, _) => const LeaguesScreen())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/favorites', builder: (_, _) => const FavoritesScreen())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/search', builder: (_, _) => const SearchScreen())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/more', builder: (_, _) => const MoreScreen())],
        ),
      ],
    ),
    // Detail pages open full screen above the bottom bar.
    GoRoute(
      path: '/match/:mid',
      parentNavigatorKey: rootNavigatorKey,
      builder: (_, s) => MatchDetailScreen(mid: int.tryParse(s.pathParameters['mid'] ?? '') ?? 0),
    ),
    GoRoute(
      path: '/league/:slug',
      parentNavigatorKey: rootNavigatorKey,
      builder: (_, s) => LeagueScreen(slug: s.pathParameters['slug']!),
    ),
    GoRoute(
      path: '/team/:slug',
      parentNavigatorKey: rootNavigatorKey,
      builder: (_, s) => TeamScreen(slug: s.pathParameters['slug']!),
    ),
    GoRoute(
      path: '/player/:slug',
      parentNavigatorKey: rootNavigatorKey,
      builder: (_, s) => PlayerScreen(slug: s.pathParameters['slug']!),
    ),
    GoRoute(path: '/transfers', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const TransfersScreen()),
    GoRoute(path: '/worldcup', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const WorldCupScreen()),
    GoRoute(path: '/top-scorers', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const TopScorersScreen()),
    GoRoute(path: '/settings', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const SettingsScreen()),
    GoRoute(path: '/about', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const AboutScreen()),
  ],
);
